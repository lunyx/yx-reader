import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// A document in a generated EPUB.
class Doc {
  const Doc(this.path, this.body, {this.title, this.head = ''});
  final String path; // relative to the OPF directory
  final String body;
  final String? title;

  /// Extra markup for the document's head (stylesheet links, styles, scripts).
  final String head;
}

/// Builds a small EPUB in memory for tests. [toc] is nav.xhtml entries
/// ("path#fragment" or "path", with a title), or null for no table of contents;
/// [ncx] writes an EPUB 2 NCX instead of a nav document.
Uint8List buildEpub({
  required List<Doc> docs,
  List<({String title, String href, List<({String title, String href})> children})>? toc,
  bool ncx = false,
  String opfDir = 'OEBPS/',
  String title = 'A Book',
  String? creator,
  String? calibreIndex,
  String? groupPosition,
  String? coverImage,
  Map<String, List<int>> images = const {},
  Map<String, List<int>> files = const {},
}) {
  final a = Archive();
  void add(String name, String text) {
    final bytes = utf8.encode(text);
    a.add(ArchiveFile(name, bytes.length, bytes));
  }

  add('mimetype', 'application/epub+zip');
  add('META-INF/container.xml',
      '<?xml version="1.0"?><container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="${opfDir}content.opf" media-type="application/oebps-package+xml"/></rootfiles></container>');
  final manifest = StringBuffer(), spine = StringBuffer();
  for (var i = 0; i < docs.length; i++) {
    manifest.write('<item id="d$i" href="${Uri.encodeFull(docs[i].path)}" media-type="application/xhtml+xml"/>');
    spine.write('<itemref idref="d$i"/>');
    add('$opfDir${docs[i].path}',
        '<?xml version="1.0" encoding="utf-8"?><html xmlns="http://www.w3.org/1999/xhtml"><head><title>${docs[i].title ?? ''}</title>${docs[i].head}</head><body>${docs[i].body}</body></html>');
  }
  files.forEach((path, bytes) => a.add(ArchiveFile('$opfDir$path', bytes.length, bytes)));
  var n = 0;
  images.forEach((path, bytes) {
    manifest.write('<item id="img${n++}" href="$path" media-type="image/png"${path == coverImage ? ' properties="cover-image"' : ''}/>');
    a.add(ArchiveFile('$opfDir$path', bytes.length, bytes));
  });
  var spineAttr = '';
  if (toc != null) {
    if (ncx) {
      String points(List<({String title, String href, List<({String title, String href})> children})> list, [int depth = 0]) => [
            for (final e in list)
              '<navPoint id="n${e.href.hashCode}" playOrder="1"><navLabel><text>${e.title}</text></navLabel><content src="${e.href}"/>'
                  '${e.children.map((c) => '<navPoint id="c${c.href.hashCode}" playOrder="2"><navLabel><text>${c.title}</text></navLabel><content src="${c.href}"/></navPoint>').join()}</navPoint>',
          ].join();
      add('${opfDir}toc.ncx', '<?xml version="1.0"?><ncx xmlns="http://www.daisy.org/z3986/2005/ncx/"><navMap>${points(toc)}</navMap></ncx>');
      manifest.write('<item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>');
      spineAttr = ' toc="ncx"';
    } else {
      String items(List<({String title, String href, List<({String title, String href})> children})> list) => [
            for (final e in list)
              '<li><a href="${e.href}">${e.title}</a>${e.children.isEmpty ? '' : '<ol>${e.children.map((c) => '<li><a href="${c.href}">${c.title}</a></li>').join()}</ol>'}</li>',
          ].join();
      add('${opfDir}nav.xhtml',
          '<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops"><body><nav epub:type="toc"><ol>${items(toc)}</ol></nav></body></html>');
      manifest.write('<item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>');
    }
  }
  add('${opfDir}content.opf',
      '<?xml version="1.0"?><package xmlns="http://www.idpf.org/2007/opf" version="3.0"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/">'
      '<dc:title>$title</dc:title>${creator == null ? '' : '<dc:creator>$creator</dc:creator>'}'
      '${calibreIndex == null ? '' : '<meta name="calibre:series_index" content="$calibreIndex"/>'}'
      '${groupPosition == null ? '' : '<meta property="group-position">$groupPosition</meta>'}'
      '</metadata><manifest>$manifest</manifest><spine$spineAttr>$spine</spine></package>');
  return Uint8List.fromList(ZipEncoder().encodeBytes(a));
}

List<({String title, String href, List<({String title, String href})> children})> tocOf(List<(String, String)> entries) => [
      for (final (t, h) in entries) (title: t, href: h, children: const <({String title, String href})>[]),
    ];
