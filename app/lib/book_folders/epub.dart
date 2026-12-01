import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;
import 'package:xml/xml.dart';

import '../core/image_size.dart';
import 'zip_reader.dart';

class EpubFormatError implements Exception {
  const EpubFormatError(this.message);
  final String message;
  @override
  String toString() => 'Not a readable EPUB: $message';
}

/// Part of one document: from the element with id [from] (null: its start) up
/// to, not including, the element with id [to] (null: its end).
class _Slice {
  const _Slice(this.doc, {this.from, this.to});
  final int doc;
  final String? from, to;
}

/// A chapter of a volume: where its text is, not the text itself.
class EpubChapter {
  EpubChapter._(this.title, this.key, this._slices, this._leadingImages, this._trailingImages);

  /// From the table of contents.
  final String title;

  /// Stable place of the chapter in the file: its first document and fragment
  /// ("OEBPS/ch1.xhtml#part2"). Survives a rescan while the book is unchanged.
  final String key;
  final List<_Slice> _slices;
  final List<String> _leadingImages, _trailingImages;
}

/// A book's chapter list and metadata, read from its saved JSON.
class EpubSummary {
  const EpubSummary({required this.creators, required this.seriesIndex, required this.coverPath, required this.chapters});
  final List<String> creators;
  final double? seriesIndex;
  final String? coverPath;
  final List<({String title, String key})> chapters;
}

/// One EPUB file: its metadata and chapters, read through a [RangeSource]
/// (only the pieces needed, never the whole file).
class EpubBook {
  EpubBook._(this._zip, this._spine, this.title, this.creators, this.seriesIndex, this.coverPath, this.chapters);

  final ZipReader _zip;
  final List<String> _spine;
  final String? title;
  final List<String> creators;

  /// Position in a series (calibre `series_index` or EPUB 3 `group-position`), if the book says.
  final double? seriesIndex;

  /// The cover image's path inside the zip, if the book names one.
  final String? coverPath;
  final List<EpubChapter> chapters;

  /// Opens the book and works out its chapters from the table of contents.
  /// [inline]: work out the chapters right here (when already running in a
  /// background isolate); otherwise that part runs in one.
  static Future<EpubBook> open(RangeSource source, {bool inline = false}) async {
    final zip = await ZipReader.open(source);
    final container = await _xml(zip, 'META-INF/container.xml');
    final opfPath = container.descendantElements.where((e) => e.name.local == 'rootfile').map((e) => e.getAttribute('full-path')).whereType<String>().firstOrNull;
    if (opfPath == null || !zip.has(opfPath)) throw const EpubFormatError('no package file');
    final opf = await _xml(zip, opfPath);
    final base = _dirOf(opfPath);

    final manifest = <String, ({String path, String type, String properties})>{};
    for (final e in _all(opf, 'item')) {
      final id = e.getAttribute('id'), href = e.getAttribute('href');
      if (id == null || href == null) continue;
      manifest[id] = (path: _resolve(base, href), type: e.getAttribute('media-type') ?? '', properties: e.getAttribute('properties') ?? '');
    }
    final spineElement = _all(opf, 'spine').firstOrNull;
    final spine = <String>[
      for (final r in spineElement == null ? const <XmlElement>[] : _all(spineElement, 'itemref'))
        if (manifest[r.getAttribute('idref')] case final item? when zip.has(item.path)) item.path,
    ];
    if (spine.isEmpty) throw const EpubFormatError('no readable content');

    // Metadata.
    String? title;
    final creators = <String>[];
    double? seriesIndex;
    String? coverId;
    for (final m in _all(opf, 'title')) {
      title ??= m.innerText.trim();
    }
    for (final m in _all(opf, 'creator')) {
      final t = m.innerText.trim();
      if (t.isNotEmpty) creators.add(t);
    }
    for (final m in _all(opf, 'meta')) {
      final name = m.getAttribute('name'), property = m.getAttribute('property');
      if (name == 'calibre:series_index') seriesIndex ??= double.tryParse(m.getAttribute('content') ?? '');
      if (property == 'group-position') seriesIndex ??= double.tryParse(m.innerText.trim());
      if (name == 'cover') coverId = m.getAttribute('content');
    }
    String? coverPath = coverId == null ? null : manifest[coverId]?.path;
    coverPath ??= manifest.values.where((i) => i.properties.split(' ').contains('cover-image')).map((i) => i.path).firstOrNull;
    if (title != null && title.isEmpty) title = null;

    // The documents are read here (input and output), and the chapters worked out
    // from them in another isolate: parsing every page of a big book would freeze the screen.
    final sources = [for (final path in spine) utf8.decode(await zip.read(path), allowMalformed: true)];
    final flat = <_TocEntry>[];
    _flatten(await _toc(zip, opf, manifest, spineElement), flat);
    final entries = [for (final e in flat) (title: e.title, href: e.href!)];
    final cover = coverPath;
    List<Map<String, Object?>> work() => _chapters(spine, [for (var i = 0; i < spine.length; i++) _Doc.parse(spine[i], sources[i])], entries, cover);
    final built = inline ? work() : await Isolate.run(work);
    if (built.isEmpty) throw const EpubFormatError('no chapters with text');
    return fromJson(source, {
      'title': title,
      'creators': creators,
      'seriesIndex': seriesIndex,
      'cover': coverPath,
      'spine': spine,
      'chapters': built,
    }, zip: zip);
  }

  /// The parsed structure as JSON, to be kept so the book needn't be parsed
  /// again while its file is unchanged; [fromJson] reads it back.
  Map<String, Object?> toJson() => {
        'title': title,
        'creators': creators,
        'seriesIndex': seriesIndex,
        'cover': coverPath,
        'spine': _spine,
        'chapters': [
          for (final c in chapters)
            {
              't': c.title,
              'k': c.key,
              's': [for (final s in c._slices) [s.doc, s.from, s.to]],
              'l': c._leadingImages,
              'e': c._trailingImages,
            },
        ],
      };

  /// A book from [toJson] output: opens the zip's index only, not the content.
  static Future<EpubBook> fromJson(RangeSource source, Map<String, Object?> json, {ZipReader? zip}) async {
    zip ??= await ZipReader.open(source);
    return EpubBook._(
      zip,
      [for (final p in json['spine']! as List) p as String],
      json['title'] as String?,
      [for (final c in json['creators']! as List) c as String],
      (json['seriesIndex'] as num?)?.toDouble(),
      json['cover'] as String?,
      [
        for (final c in json['chapters']! as List)
          EpubChapter._(
            (c as Map)['t'] as String,
            c['k'] as String,
            [for (final s in c['s'] as List) _Slice((s as List)[0] as int, from: s[1] as String?, to: s[2] as String?)],
            [for (final p in c['l'] as List) p as String],
            [for (final p in c['e'] as List) p as String],
          ),
      ],
    );
  }

  /// What the file list needs from a book's JSON, without opening anything.
  static EpubSummary summaryOf(Map<String, Object?> json) => EpubSummary(
        creators: [for (final c in json['creators']! as List) c as String],
        seriesIndex: (json['seriesIndex'] as num?)?.toDouble(),
        coverPath: json['cover'] as String?,
        chapters: [for (final c in json['chapters']! as List) (title: (c as Map)['t'] as String, key: c['k'] as String)],
      );

  /// Documents in reading order.
  int get documentCount => _spine.length;

  /// The zip path of document [index] in reading order.
  String documentPath(int index) => _spine[index];

  /// Index of the document at a zip path, or null.
  int? documentIndexOfPath(String zipPath) {
    final i = _spine.indexOf(zipPath);
    return i < 0 ? null : i;
  }

  /// Whether the zip has an entry at this path.
  bool hasEntry(String zipPath) => _zip.has(zipPath);

  /// Index of the document a chapter key ("path#fragment") starts in, or null.
  int? documentIndexOf(String key) {
    final i = _spine.indexOf(key.split('#').first);
    return i < 0 ? null : i;
  }

  /// An entry of the zip (an image, say).
  Future<Uint8List> readEntry(String zipPath) => _zip.read(zipPath);

  final _sizes = <String, ({int width, int height})?>{};

  /// The image's pixel size, from its header, so its space is known before it loads.
  Future<String> _sizeAttributes(String zipPath) async {
    if (!_sizes.containsKey(zipPath)) {
      try {
        _sizes[zipPath] = imageSize(await _zip.readPrefix(zipPath, 128 * 1024)); // the header is enough
      } on Object {
        _sizes[zipPath] = null;
      }
    }
    final s = _sizes[zipPath];
    return s == null ? '' : ' width="${s.width}" height="${s.height}"';
  }

  /// The chapter's HTML. [imageRef] turns an image's path inside the zip into
  /// what the reader should load; images carry their size.
  Future<String> chapterHtml(EpubChapter chapter, {required String Function(String zipPath) imageRef}) async {
    final out = StringBuffer();
    Future<String> img(String path) async =>
        '<p><img src="${const HtmlEscape(HtmlEscapeMode.attribute).convert(imageRef(path))}"${await _sizeAttributes(path)}></p>';
    for (final p in chapter._leadingImages) {
      out.write(await img(p));
    }
    for (final s in chapter._slices) {
      final doc = await _Doc.read(_zip, _spine[s.doc]);
      final body = doc.body();
      _cut(body, from: s.from, to: s.to);
      if (identical(s, chapter._slices.first)) _dropLeadingTitle(body, chapter.title);
      for (final image in body.querySelectorAll('img, image')) {
        final src = _imageSource(image);
        if (src == null) continue;
        final target = _resolve(_dirOf(_spine[s.doc]), src);
        image.attributes['src'] = imageRef(target);
        image.attributes.remove('srcset');
        await _sizeAttributes(target); // reads the size into the cache
        final size = _sizes[target];
        if (size != null) {
          image.attributes['width'] = '${size.width}';
          image.attributes['height'] = '${size.height}';
        }
      }
      out.write(body.innerHtml);
    }
    for (final p in chapter._trailingImages) {
      out.write(await img(p));
    }
    return out.toString();
  }
}

// --- reading the package ---

Future<XmlDocument> _xml(ZipReader zip, String path) async {
  try {
    return XmlDocument.parse(utf8.decode(await zip.read(path), allowMalformed: true));
  } on XmlException catch (e) {
    throw EpubFormatError('$path is not valid XML (${e.message})');
  } on ZipFormatError catch (e) {
    throw EpubFormatError(e.message);
  }
}

Iterable<XmlElement> _all(XmlNode node, String local) => node.descendantElements.where((e) => e.name.local == local);

String _dirOf(String path) {
  final i = path.lastIndexOf('/');
  return i < 0 ? '' : path.substring(0, i + 1);
}

/// [href] (maybe percent-encoded, maybe with a fragment) relative to the directory [base], as a path inside the zip.
String _resolve(String base, String href) {
  var h = href;
  final hash = h.indexOf('#');
  if (hash >= 0) h = h.substring(0, hash);
  try {
    h = Uri.decodeFull(h);
  } on Object {
    // keep as is
  }
  final out = <String>[];
  for (final part in '$base$h'.split('/')) {
    if (part == '..') {
      if (out.isNotEmpty) out.removeLast();
    } else if (part != '.' && part.isNotEmpty) {
      out.add(part);
    }
  }
  return out.join('/');
}

String? _fragmentOf(String href) {
  final hash = href.indexOf('#');
  if (hash < 0 || hash == href.length - 1) return null;
  try {
    return Uri.decodeComponent(href.substring(hash + 1));
  } on Object {
    return href.substring(hash + 1);
  }
}

String? _imageSource(dom.Element e) => e.attributes['src'] ?? e.attributes['xlink:href'] ?? e.attributes['href'];

class _Doc {
  _Doc._(this.path, this._source, this.textLength, this.images);
  final String path;
  final String _source;
  dom.Element? _parsed;

  /// Characters of text in the document.
  final int textLength;

  /// Image paths inside the zip, in order.
  final List<String> images;

  static Future<_Doc> read(ZipReader zip, String path) async => parse(path, utf8.decode(await zip.read(path), allowMalformed: true));

  /// Reads the document's text length and pictures with plain text matching:
  /// parsing every page of a big book is slow, and a page is only parsed (below)
  /// when a piece has to be cut from it.
  static _Doc parse(String path, String source) {
    final images = <String>[];
    for (final m in _imageTag.allMatches(source)) {
      final a = _imageAddress.firstMatch(m[0]!);
      final src = a == null ? null : (a[1] ?? a[2] ?? a[3]);
      if (src != null && src.isNotEmpty && !src.startsWith('data:')) images.add(_resolve(_dirOf(path), _unescape(src)));
    }
    return _Doc._(path, source, _quickTextLength(source), images);
  }

  static final _imageTag = RegExp(r'<(?:img|image)\b[^>]*>', caseSensitive: false);
  static final _imageAddress = RegExp(r'''\b(?:src|xlink:href|href)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))''', caseSensitive: false);
  static String _unescape(String s) => s.replaceAll('&amp;', '&');

  /// The body, parsed once, as a copy to cut from.
  dom.Element body() => (_parsed ??= html.parse(_source).body ?? dom.Element.tag('body')).clone(true);
}

/// Characters of text in a page, counted without parsing it: from the body on,
/// without scripts, styles and tags; entities count as one character; runs of
/// whitespace as one.
int _quickTextLength(String source) {
  var s = source;
  final body = RegExp(r'<body\b[^>]*>', caseSensitive: false).firstMatch(s);
  if (body != null) s = s.substring(body.end);
  s = s.replaceAll(RegExp(r'<(script|style)\b[\s\S]*?</\1\s*>', caseSensitive: false), '');
  s = s.replaceAll(RegExp(r'<[^>]*>'), '');
  s = s.replaceAll(RegExp(r'&(?:nbsp|#160|#xa0);', caseSensitive: false), ' ');
  s = s.replaceAll(RegExp(r'&(?:[a-z][a-z0-9]*|#\d+|#x[0-9a-f]+);', caseSensitive: false), 'x');
  return s.replaceAll(RegExp(r'[\s\u00a0]+'), ' ').trim().length;
}

// --- table of contents ---

class _TocEntry {
  _TocEntry(this.title, this.href, this.children);
  final String title;

  /// Resolved path inside the zip plus "#fragment", or null for a heading without a target.
  final String? href;
  final List<_TocEntry> children;
}

Future<List<_TocEntry>> _toc(ZipReader zip, XmlDocument opf, Map<String, ({String path, String type, String properties})> manifest, XmlElement? spine) async {
  final nav = manifest.values.where((i) => i.properties.split(' ').contains('nav')).firstOrNull;
  if (nav != null && zip.has(nav.path)) {
    final entries = _navDocument(utf8.decode(await zip.read(nav.path), allowMalformed: true), _dirOf(nav.path));
    if (entries.isNotEmpty) return entries;
  }
  final ncxId = spine?.getAttribute('toc');
  final ncx = (ncxId == null ? null : manifest[ncxId]) ?? manifest.values.where((i) => i.type == 'application/x-dtbncx+xml').firstOrNull;
  if (ncx != null && zip.has(ncx.path)) {
    try {
      final doc = XmlDocument.parse(utf8.decode(await zip.read(ncx.path), allowMalformed: true));
      final map = _all(doc, 'navMap').firstOrNull;
      if (map != null) return _ncxPoints(map, _dirOf(ncx.path));
    } on XmlException {
      // fall through: no usable table of contents
    }
  }
  return const [];
}

List<_TocEntry> _ncxPoints(XmlElement parent, String base) => [
      for (final p in parent.childElements.where((e) => e.name.local == 'navPoint'))
        () {
          final label = (_all(p, 'text').firstOrNull?.innerText ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
          final src = p.childElements.where((e) => e.name.local == 'content').firstOrNull?.getAttribute('src');
          final href = src == null ? null : _withFragment(base, src);
          return _TocEntry(label, href, _ncxPoints(p, base));
        }(),
    ];

String _withFragment(String base, String href) {
  final path = _resolve(base, href);
  final hash = href.indexOf('#');
  return hash < 0 ? path : '$path${href.substring(hash)}';
}

List<_TocEntry> _navDocument(String source, String base) {
  final navs = html.parse(source).querySelectorAll('nav');
  if (navs.isEmpty) return const [];
  final toc = navs.where((n) => (n.attributes['epub:type'] ?? n.attributes['type'] ?? '').split(' ').contains('toc')).firstOrNull ?? navs.first;
  final list = toc.querySelector('ol') ?? toc.querySelector('ul');
  return list == null ? const [] : _navList(list, base);
}

List<_TocEntry> _navList(dom.Element list, String base) => [
      for (final li in list.children.where((e) => e.localName == 'li'))
        () {
          final a = li.children.where((e) => e.localName == 'a').firstOrNull;
          final heading = a ?? li.children.where((e) => e.localName == 'span').firstOrNull;
          final sub = li.children.where((e) => e.localName == 'ol' || e.localName == 'ul').firstOrNull;
          final href = a?.attributes['href'];
          return _TocEntry((heading?.text ?? '').replaceAll(RegExp(r'\s+'), ' ').trim(), href == null ? null : _withFragment(base, href),
              sub == null ? const [] : _navList(sub, base));
        }(),
    ];

/// The entries that are chapters, in order: leaves, and parents with a target of their own.
void _flatten(List<_TocEntry> entries, List<_TocEntry> out) {
  for (final e in entries) {
    if (e.href != null && !e.children.any((c) => c.href == e.href)) out.add(e);
    _flatten(e.children, out);
  }
}

// --- chapters ---

/// The chapters of a book as JSON (see [EpubBook.toJson]), from its documents
  /// and the table of contents' entries. Pure: runs in another isolate.
List<Map<String, Object?>> _chapters(List<String> spine, List<_Doc> docs, List<({String title, String href})> flat, String? coverPath) {
  final index = {for (var i = 0; i < spine.length; i++) spine[i]: i};
  // (title, doc, fragment) for each entry whose document is in the reading order.
  var entries = <({String title, int doc, String? fragment})>[
    for (final e in flat)
      if (index[e.href.split('#').first] case final doc?) (title: e.title, doc: doc, fragment: _fragmentOf(e.href)),
  ];
  if (entries.isEmpty) {
    // No usable table of contents: one chapter per document.
    entries = [for (var i = 0; i < spine.length; i++) (title: '', doc: i, fragment: null)];
  }
  // Keep reading order if the table of contents wanders (stable on ties).
  final order = List.generate(entries.length, (i) => i)..sort((a, b) => entries[a].doc != entries[b].doc ? entries[a].doc - entries[b].doc : a - b);
  entries = [for (final i in order) entries[i]];

  // Images of illustration-only documents before the first chapter go to it (the cover does not).
  final leading = <String>[
    for (var d = 0; d < entries.first.doc; d++)
      if (docs[d].textLength < _minText) ...docs[d].images.where((p) => p != coverPath),
  ];

  final built = <({String title, String key, List<_Slice> slices, int text, List<String> images})>[];
  for (var i = 0; i < entries.length; i++) {
    final e = entries[i];
    final next = i + 1 < entries.length ? entries[i + 1] : null;
    final slices = <_Slice>[];
    if (next != null && next.doc == e.doc) {
      slices.add(_Slice(e.doc, from: e.fragment, to: next.fragment));
    } else {
      slices.add(_Slice(e.doc, from: e.fragment));
      final lastFull = next == null ? spine.length - 1 : next.doc - 1;
      for (var d = e.doc + 1; d <= lastFull; d++) {
        slices.add(_Slice(d));
      }
      if (next?.fragment != null) slices.add(_Slice(next!.doc, to: next.fragment));
    }
    // Text per piece, and the images of the pieces that are only pictures (a page of plates, a cover).
    var text = 0;
    final pictures = <String>[];
    for (final s in slices) {
      final whole = s.from == null && s.to == null;
      final info = whole ? (text: docs[s.doc].textLength, images: docs[s.doc].images) : _sliceInfo(docs[s.doc], s);
      text += info.text;
      if (info.text < _minText) pictures.addAll(info.images.where((p) => p != coverPath));
    }
    final title = e.title.isNotEmpty ? e.title : _docTitle(docs[e.doc], e.doc);
    built.add((title: title, key: e.fragment == null ? spine[e.doc] : '${spine[e.doc]}#${e.fragment}', slices: slices, text: text, images: pictures));
  }

  // What is not a chapter to read: pages with hardly any text at the start or
  // end of the book (a title page, a half-title, a page of plates), and the
  // book's own boilerplate (contents, copyright, newsletter, ads for other
  // books) wherever it is. Their pictures go to the start of the next chapter,
  // or the end of the last; their text is dropped. A short chapter in the
  // middle is kept. If that would leave nothing, every chapter with any text is kept.
  bool real(({String title, String key, List<_Slice> slices, int text, List<String> images}) c) => c.text >= _minText && !_boilerplate(c.title);
  final firstReal = built.indexWhere(real);
  final lastReal = built.lastIndexWhere(real);
  List<Map<String, Object?>> assemble(bool Function(int index, ({String title, String key, List<_Slice> slices, int text, List<String> images}) c) keep) {
    final out = <Map<String, Object?>>[];
    var carry = [...leading];
    for (var i = 0; i < built.length; i++) {
      final c = built[i];
      if (!keep(i, c)) {
        carry.addAll(c.images);
        continue;
      }
      out.add(_chapterJson(c.title, c.key, c.slices, carry, const []));
      carry = [];
    }
    if (carry.isNotEmpty && out.isNotEmpty) {
      final last = out.removeLast();
      last['e'] = [...(last['e']! as List), ...carry];
      out.add(last);
    }
    return out;
  }

  final chapters = assemble((i, c) => c.text > 0 && !_boilerplate(c.title) && (c.text >= _minText || (i > firstReal && i < lastReal)));
  return chapters.isNotEmpty ? chapters : assemble((i, c) => c.text > 0);
}

/// Pages with less text than this are not read as chapters.
const _minText = 60;

/// Titles of front and back matter that is not part of the story.
final _boilerplatePattern = RegExp(
  r'^(table of )?contents?( page)?$|^(book )?title( page)?$|^half[ -]?title( page)?$|^copyrights?( page)?( and credits?)?$|^credits?$|'
  r'^colou?r (inserts?|illustrations?|plates?|pages?)$|^newsletter$|^(also|other books|more books) by\b.*|^cover( page)?$|^insert$',
  caseSensitive: false,
);

bool _boilerplate(String title) => _boilerplatePattern.hasMatch(title.replaceAll(RegExp(r'\s+'), ' ').trim().replaceAll(RegExp(r'[.:!]+$'), ''));

/// Text and images of one piece of a document.
({int text, List<String> images}) _sliceInfo(_Doc doc, _Slice s) {
  final body = doc.body();
  _cut(body, from: s.from, to: s.to);
  return (
    text: _textLength(body),
    images: [
      for (final e in body.querySelectorAll('img, image'))
        if (_imageSource(e) case final src? when !src.startsWith('data:')) _resolve(_dirOf(doc.path), src),
    ],
  );
}

Map<String, Object?> _chapterJson(String title, String key, List<_Slice> slices, List<String> leading, List<String> trailing) => {
      't': title,
      'k': key,
      's': [for (final s in slices) [s.doc, s.from, s.to]],
      'l': leading,
      'e': trailing,
    };

/// Characters of text, with runs of whitespace (indentation, line breaks) counted as one.
int _textLength(dom.Element body) => body.text.replaceAll(RegExp(r'[\s\u00a0]+'), ' ').trim().length;

String _docTitle(_Doc doc, int index) {
  final parsed = html.parse(doc._source);
  final t = (parsed.querySelector('h1,h2,h3')?.text ?? parsed.querySelector('title')?.text ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.isEmpty ? 'Part ${index + 1}' : t;
}

String _letters(String text) => text.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '');

/// Removes the chapter's title from the top of its text when the book repeats
/// it there ("322" and "Echoes and Accusations" in two headings, for the title
/// "322. Echoes and Accusations"): the reader shows the title itself.
void _dropLeadingTitle(dom.Element body, String title) {
  final wanted = _letters(title);
  if (wanted.isEmpty) return;
  final candidates = <dom.Element>[];
  for (final e in body.querySelectorAll('h1,h2,h3,h4,h5,h6,p,div')) {
    if (e.querySelector('h1,h2,h3,h4,h5,h6,p,div') != null) continue; // a wrapper, not a line
    if (_letters(e.text).isEmpty && e.querySelector('img,image') == null) continue; // an empty spacer
    candidates.add(e);
    if (candidates.length == 3) break;
  }
  var joined = '';
  for (var n = 0; n < candidates.length; n++) {
    final e = candidates[n];
    if (e.querySelector('img,image') != null || e.text.trim().length > 120) return;
    joined += _letters(e.text);
    if (joined == wanted) {
      // Only if the chapter has more than its title (a chapter that is just its title keeps it).
      if (_letters(body.text) == joined && body.querySelector('img,image') == null) return;
      for (final used in candidates.take(n + 1)) {
        used.remove();
      }
      return;
    }
    if (!wanted.startsWith(joined)) return;
  }
}

/// Removes everything before the element with id [from] and from the element
/// with id [to] on. A fragment that isn't found is ignored.
void _cut(dom.Element body, {String? from, String? to}) {
  dom.Element? find(String id) => body.querySelectorAll('[id]').where((e) => e.id == id).firstOrNull ?? body.querySelectorAll('[name]').where((e) => e.attributes['name'] == id).firstOrNull;
  final end = to == null ? null : find(to);
  if (end != null) {
    // The element and everything after it at each level up to the body.
    dom.Node n = end;
    var includeSelf = true;
    while (n.parentNode != null && n != body) {
      final siblings = n.parentNode!.nodes;
      final at = siblings.indexOf(n);
      for (final s in siblings.sublist(includeSelf ? at : at + 1)) {
        s.remove();
      }
      includeSelf = false;
      n = n.parentNode!;
    }
  }
  final start = from == null ? null : find(from);
  if (start != null) {
    dom.Node n = start;
    while (n.parentNode != null && n != body) {
      final siblings = n.parentNode!.nodes;
      for (final s in siblings.sublist(0, siblings.indexOf(n))) {
        s.remove();
      }
      n = n.parentNode!;
    }
  }
}

/// Everything a book folder source needs to know about an EPUB held in memory:
/// its SHA-256, and (unless the hash is [unchangedHash], in which case nothing
/// needs reading again) the book's structure as JSON. Meant to run in a
/// background isolate: hashing and reading a big book would freeze the screen.
Future<({String hash, Map<String, Object?>? book})> analyzeEpub(Uint8List bytes, {String? unchangedHash}) async {
  final hash = sha256.convert(bytes).toString();
  if (hash == unchangedHash) return (hash: hash, book: null);
  final book = await EpubBook.open(MemoryRangeSource(bytes), inline: true);
  return (hash: hash, book: book.toJson());
}
