import 'dart:math' as math;

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

/// A styled run of text inside a block.
class TextRun {
  const TextRun(this.text,
      {this.bold = false, this.italic = false, this.underline = false, this.strike = false, this.sup = false, this.sub = false, this.href, this.noteId});
  final String text;
  final bool bold, italic, underline, strike, sup, sub;
  final String? href;

  /// Set on a footnote marker ("[1]"): the key of its note in [ChapterContent.notes].
  final String? noteId;

  TextRun withText(String t) =>
      TextRun(t, bold: bold, italic: italic, underline: underline, strike: strike, sup: sup, sub: sub, href: href, noteId: noteId);
  TextRun withNote(String? id) =>
      TextRun(text, bold: bold, italic: italic, underline: underline, strike: strike, sup: sup, sub: sub, href: href, noteId: id);
  bool sameStyle(TextRun o) =>
      bold == o.bold &&
      italic == o.italic &&
      underline == o.underline &&
      strike == o.strike &&
      sup == o.sup &&
      sub == o.sub &&
      href == o.href &&
      noteId == o.noteId;
}

enum TextKind { paragraph, heading, quote, listItem }

/// One block of cleaned chapter content.
sealed class Block {
  const Block();

  /// The block's text as it counts for position anchors ('' for non-text blocks).
  String get text;
}

class TextBlock extends Block {
  TextBlock(this.kind, this.runs, {this.level = 0}) : text = runs.map((r) => r.text).join();
  final TextKind kind;
  final List<TextRun> runs;

  /// Heading level (1–6).
  final int level;
  @override
  final String text;
}

class SceneBreak extends Block {
  const SceneBreak();
  @override
  String get text => '';
}

class ImageBlock extends Block {
  const ImageBlock(this.src, {this.width, this.height});
  final String src;

  /// Pixel size when the page says it (or the book's file does), so the space
  /// is known before the image loads.
  final int? width, height;

  /// Width over height, if both are known.
  double? get aspect => width != null && height != null && width! > 0 && height! > 0 ? width! / height! : null;
  @override
  String get text => '';
}

/// A footnote / translator's note, shown in a popup when its marker is tapped.
class Note {
  const Note({required this.label, required this.body, required this.blocks});

  /// The marker as written, e.g. "[1]".
  final String label;

  /// The note's text, without its leading number.
  final List<TextBlock> body;

  /// Where the note sits in the chapter ([start, end) block indices). Empty for an inline note
  /// ("[ref]…[/ref]"), whose text was taken out of its paragraph and is only in [body].
  final (int, int) blocks;

  String get text => body.map((b) => b.text).join('\n');
}

/// A chapter reduced to clean blocks. Its normalized text (block texts joined
/// with '\n') is what text anchors index into; see docs/architecture/local-data.md.
///
/// Notes stay in [blocks] (so anchors don't depend on display settings);
/// [hideable] lists the note blocks the reader may leave out because their
/// markers open them in a popup.
class ChapterContent {
  ChapterContent(this.blocks, {this.notes = const {}, this.hideable = const {}}) {
    var offset = 0;
    for (final b in blocks) {
      starts.add(offset);
      offset += b.text.length + 1;
    }
    normalizedText = blocks.map((b) => b.text).join('\n');
  }

  final List<Block> blocks;
  final List<int> starts = [];
  late final String normalizedText;
  final Map<String, Note> notes;
  final Set<int> hideable;

  int get length => normalizedText.length;

  /// Length up to the hideable notes (always at the end), for progress.
  int get readableLength => hideable.isEmpty ? length : math.max(0, starts[hideable.reduce(math.min)] - 1);

  /// Block containing normalized-text [offset], and the offset within it.
  (int block, int inBlock) locate(int offset) {
    if (blocks.isEmpty) return (0, 0);
    var lo = 0, hi = starts.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      starts[mid] <= offset ? lo = mid : hi = mid - 1;
    }
    return (lo, (offset - starts[lo]).clamp(0, blocks[lo].text.length));
  }
}

const _skip = {'script', 'style', 'iframe', 'noscript', 'svg', 'button', 'form', 'input', 'select', 'textarea', 'nav', 'ins', 'object', 'embed', 'canvas', 'template', 'head', 'title', 'meta', 'link'};
const _blocks = {'p', 'div', 'section', 'article', 'main', 'header', 'footer', 'aside', 'blockquote', 'li', 'ul', 'ol', 'dl', 'dt', 'dd', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'pre', 'table', 'tbody', 'thead', 'tr', 'td', 'th', 'figure', 'figcaption', 'center', 'hr', 'br', 'body', 'html'};
final _sceneBreak = RegExp(r'^[\s*~#=_\-—–•·◇◆○●❖✦✧☆★◈※]{3,}$');
final _spaces = RegExp(r'[ \t\r\n\f ​]+');

/// Text of a footnote marker: [1], (1), 1, *, †, ¹.
final _markerText = RegExp(r'^(\[\d{1,3}\]|\(\d{1,3}\)|\d{1,3}|\*{1,3}|[†‡]|[¹²³⁴⁵⁶⁷⁸⁹⁰]{1,3}|\[[a-z]\])$');

/// A plain-text marker in story text, and a note paragraph it can refer to.
final _plainMarker = RegExp(r'\[(\d{1,3})\]');
final _plainNote = RegExp(r'^\[(\d{1,3})\]\s*\S');

/// "1. note" / "1) note": only accepted in the notes area at the end.
final _numberedNote = RegExp(r'^(\d{1,3})[.)]\s+\S');

/// A back-link glyph left as text at the end of a note ("… ☜").
final _backLink = RegExp(r'\s*[☜↩⤴↑^]+\s*$');

/// A note's leading number, dropped in the popup ("1. ", "[1] ", "* ").
final _noteLabel = RegExp(r'^\s*(\[\d{1,3}\]|\(\d{1,3}\)|\d{1,3}[.):]|\*{1,3}|[†‡]|[¹²³⁴⁵⁶⁷⁸⁹⁰]{1,3})\s*');

/// A heading line for a notes section ("TL Note:", "Translator's Notes").
final _notesHeading = RegExp(r"^(tl|t/n|tn|translator'?s?|author'?s?|editor'?s?)\s*notes?\s*:?$", caseSensitive: false);

/// A paragraph that is only a long hex id, digits and letters mixed: a site's watermark, never
/// story text. AllNovelFull ends Emperor's Domination chapters with one ("62e886631a93af4356fc7a46").
final _idLine = RegExp(r'^(?=[0-9a-f]*\d)(?=[0-9a-f]*[a-f])[0-9a-f]{20,64}$', caseSensitive: false);

/// A WordPress footnote shortcode left in the text: "[ref]note[/ref]" (any case).
final _refNote = RegExp(r'\[ref(?:\s[^\]]*)?\](.*?)\[/ref\]', caseSensitive: false, dotAll: true);

/// Cleans a plugin's chapter HTML into blocks: keeps structure, drops site
/// styling, scripts, embeds and empty markup. [junkRules] removes matching
/// paragraphs (e.g. "read this on our site").
/// The addresses of the images in a chapter's HTML, as the reader would show them.
List<String> imageSourcesOf(String html) => [for (final b in cleanChapter(html).blocks) if (b is ImageBlock) b.src];

ChapterContent cleanChapter(String source, {List<RegExp> junkRules = const []}) {
  final doc = html.parseFragment(source);

  // Linked notes: <a href="#id">[1]</a> pointing at a block element in the chapter.
  final byId = <String, dom.Element>{for (final e in doc.querySelectorAll('[id]')) e.id: e};
  final noteTargets = <String>{
    for (final a in doc.querySelectorAll('a[href^="#"]'))
      if (byId[_fragment(a.attributes['href']!)] case final t?)
        if (_markerText.hasMatch(a.text.trim()) && _blocks.contains(t.localName) && !_contains(t, a)) t.id,
  };
  final noteRanges = <String, (int, int)>{};
  var inNote = 0;

  final out = <Block>[];
  var runs = <TextRun>[];
  var kind = TextKind.paragraph;
  var level = 0;

  void flush() {
    // Merge adjacent same-style runs, collapse whitespace, trim the block.
    final merged = <TextRun>[];
    for (final r in runs) {
      final t = r.text.replaceAll(_spaces, ' ');
      if (t.isEmpty) continue;
      if (merged.isNotEmpty && merged.last.sameStyle(r)) {
        merged[merged.length - 1] = merged.last.withText(merged.last.text + t);
      } else {
        merged.add(r.withText(t));
      }
    }
    runs = <TextRun>[];
    if (merged.isEmpty) return;
    merged[0] = merged[0].withText(merged[0].text.trimLeft());
    merged[merged.length - 1] = merged.last.withText(merged.last.text.trimRight());
    merged.removeWhere((r) => r.text.isEmpty);
    if (merged.isEmpty) return;
    final text = merged.map((r) => r.text).join();
    if (_sceneBreak.hasMatch(text)) {
      if (out.isNotEmpty && out.last is! SceneBreak) out.add(const SceneBreak());
      return;
    }
    if (_idLine.hasMatch(text) || junkRules.any((r) => r.hasMatch(text))) return;
    out.add(TextBlock(kind, merged, level: level));
  }

  void walk(dom.Node node, TextRun style, TextKind blockKind, int headingLevel) {
    if (node is dom.Text) {
      if (node.text.trim().isEmpty && runs.isEmpty) return;
      kind = blockKind;
      level = headingLevel;
      runs.add(style.withText(node.text));
      return;
    }
    if (node is! dom.Element) return;
    final tag = node.localName ?? '';
    if (_skip.contains(tag)) return;
    final href = node.attributes['href'];
    if (tag == 'a' && href != null && href.startsWith('#')) {
      final target = _fragment(href);
      if (noteTargets.contains(target) && _markerText.hasMatch(node.text.trim()) && inNote == 0) {
        kind = blockKind;
        level = headingLevel;
        runs.add(style.withText(node.text.trim()).withNote(target));
        return;
      }
      // A note's link back to its marker (often just an icon).
      if (inNote > 0) return;
    }
    if (noteTargets.contains(node.id)) {
      flush();
      final start = out.length;
      inNote++;
      for (final child in node.nodes) {
        walk(child, style, blockKind, headingLevel);
      }
      inNote--;
      flush();
      noteRanges[node.id] = (start, out.length);
      return;
    }
    if (tag == 'br') return flush();
    if (tag == 'hr') {
      flush();
      if (out.isNotEmpty && out.last is! SceneBreak) out.add(const SceneBreak());
      return;
    }
    if (tag == 'img') {
      final src = node.attributes['data-src'] ?? node.attributes['src'];
      if (src != null && src.isNotEmpty && !src.startsWith('data:')) {
        flush();
        out.add(ImageBlock(src, width: int.tryParse(node.attributes['width'] ?? ''), height: int.tryParse(node.attributes['height'] ?? '')));
      }
      return;
    }
    var k = blockKind, lvl = headingLevel;
    if (tag.length == 2 && tag[0] == 'h' && '123456'.contains(tag[1])) {
      k = TextKind.heading;
      lvl = int.parse(tag[1]);
    } else if (tag == 'blockquote') {
      k = TextKind.quote;
    } else if (tag == 'li') {
      k = TextKind.listItem;
    }
    final s = switch (tag) {
      'b' || 'strong' => TextRun('', bold: true, italic: style.italic, underline: style.underline, strike: style.strike, sup: style.sup, sub: style.sub, href: style.href),
      'i' || 'em' || 'cite' || 'dfn' => TextRun('', bold: style.bold, italic: true, underline: style.underline, strike: style.strike, sup: style.sup, sub: style.sub, href: style.href),
      'u' => TextRun('', bold: style.bold, italic: style.italic, underline: true, strike: style.strike, sup: style.sup, sub: style.sub, href: style.href),
      's' || 'del' || 'strike' => TextRun('', bold: style.bold, italic: style.italic, underline: style.underline, strike: true, sup: style.sup, sub: style.sub, href: style.href),
      'sup' => TextRun('', bold: style.bold, italic: style.italic, underline: style.underline, strike: style.strike, sup: true, href: style.href),
      'sub' => TextRun('', bold: style.bold, italic: style.italic, underline: style.underline, strike: style.strike, sub: true, href: style.href),
      'a' => TextRun('', bold: style.bold, italic: style.italic, underline: style.underline, strike: style.strike, sup: style.sup, sub: style.sub, href: node.attributes['href']),
      _ => style,
    };
    final isBlock = _blocks.contains(tag);
    if (isBlock) flush();
    for (final child in node.nodes) {
      walk(child, s, k, lvl);
    }
    if (isBlock) flush();
  }

  for (final n in doc.nodes) {
    walk(n, const TextRun(''), TextKind.paragraph, 0);
  }
  flush();
  while (out.isNotEmpty && out.last is SceneBreak) {
    out.removeLast();
  }
  final inline = _inlineNotes(out);
  return _withNotes(out, noteRanges, inline);
}

/// Label of the marker an inline note collapses to.
const _inlineLabel = '[note]';

/// Collapses "[ref]note[/ref]" shortcodes in place: each becomes a "[note]" marker in its
/// paragraph that opens the note in a popup (AllNovelFull's Emperor's Domination ch. 5100:
/// "…not wanting to continue. [Ref] The lore can be … necessary[/ref]"). The note belongs to
/// that spot, so it isn't paired with a "[n]" marker elsewhere. Returns the note bodies by id.
Map<String, List<TextBlock>> _inlineNotes(List<Block> blocks) {
  final notes = <String, List<TextBlock>>{};
  for (var i = 0; i < blocks.length; i++) {
    final b = blocks[i];
    if (b is! TextBlock) continue;
    final text = b.text;
    final found = _refNote.allMatches(text).toList();
    if (found.isEmpty) continue;
    final runs = <TextRun>[];
    var at = 0;
    for (final m in found) {
      runs.addAll(_sliceRuns(b.runs, at, m.start));
      // The note's text: after the opening tag's "]", before "[/ref]".
      final body = _trimRuns(_sliceRuns(b.runs, m.start + m[0]!.indexOf(']') + 1, m.end - '[/ref]'.length));
      if (body.isNotEmpty) {
        final id = 'ref${notes.length}';
        notes[id] = [TextBlock(TextKind.paragraph, body)];
        runs.add(TextRun(_inlineLabel).withNote(id));
      }
      at = m.end;
    }
    runs.addAll(_sliceRuns(b.runs, at, text.length));
    // An empty shortcode leaves "a  b": collapse the double space it would leave.
    final merged = <TextRun>[];
    for (final r in runs) {
      final t = merged.isNotEmpty && merged.last.noteId == null && merged.last.text.endsWith(' ') && r.noteId == null
          ? r.text.replaceFirst(RegExp(r'^ +'), '')
          : r.text;
      if (t.isNotEmpty) merged.add(r.withText(t));
    }
    final kept = _trimRuns(merged);
    if (kept.isEmpty) {
      blocks.removeAt(i--);
    } else {
      blocks[i] = TextBlock(b.kind, kept, level: b.level);
    }
  }
  return notes;
}

/// The runs covering characters [start, end) of their joined text.
List<TextRun> _sliceRuns(List<TextRun> runs, int start, int end) {
  final out = <TextRun>[];
  var pos = 0;
  for (final r in runs) {
    final s = math.max(start, pos), e = math.min(end, pos + r.text.length);
    if (s < e) out.add(r.withText(r.text.substring(s - pos, e - pos)));
    pos += r.text.length;
  }
  return out;
}

/// [runs] without leading ([start]) and trailing ([end]) whitespace, and without empty runs.
List<TextRun> _trimRuns(List<TextRun> runs, {bool start = true, bool end = true}) {
  final out = [...runs];
  while (start && out.isNotEmpty) {
    final t = out.first.text.trimLeft();
    if (t.isNotEmpty) {
      out[0] = out.first.withText(t);
      break;
    }
    out.removeAt(0);
  }
  while (end && out.isNotEmpty) {
    final t = out.last.text.trimRight();
    if (t.isNotEmpty) {
      out[out.length - 1] = out.last.withText(t);
      break;
    }
    out.removeLast();
  }
  return out;
}

String _fragment(String href) => Uri.decodeComponent(href.substring(1));

bool _contains(dom.Element ancestor, dom.Element e) {
  for (dom.Node? n = e; n != null; n = n.parent) {
    if (identical(n, ancestor)) return true;
  }
  return false;
}

/// Pairs plain-text "[n]" markers with "[n] …" note paragraphs, builds the
/// notes, and works out which note blocks the reader may hide.
ChapterContent _withNotes(List<Block> blocks, Map<String, (int, int)> linked, Map<String, List<TextBlock>> inline) {
  final ranges = {...linked};
  final inLinkedNote = <int>{for (final (a, b) in linked.values) for (var i = a; i < b; i++) i};

  // The notes area: trailing paragraphs that look like notes (or a "TL Note:"
  // heading), after the last story paragraph; scene breaks don't end it.
  final trailing = <int>{};
  for (var i = blocks.length - 1; i >= 0; i--) {
    final b = blocks[i];
    if (b is SceneBreak) continue;
    if (b is! TextBlock || inLinkedNote.contains(i)) break;
    final t = b.text.trim();
    if (_plainNote.hasMatch(t) || _numberedNote.hasMatch(t) || _notesHeading.hasMatch(t)) {
      trailing.add(i);
    } else {
      break;
    }
  }

  // Plain markers pair with the first matching note paragraph after them
  // (numbering may restart). "[n] note" counts anywhere after the marker;
  // "n. note" only in the notes area, so a numbered list in the story never
  // passes for notes.
  final notePara = <int, int>{}; // block -> number
  for (var i = 0; i < blocks.length; i++) {
    final b = blocks[i];
    if (b is TextBlock && !inLinkedNote.contains(i)) {
      final m = _plainNote.firstMatch(b.text) ?? (trailing.contains(i) ? _numberedNote.firstMatch(b.text.trim()) : null);
      if (m != null) notePara[i] = int.parse(m[1]!);
    }
  }
  if (notePara.isNotEmpty) {
    for (var i = 0; i < blocks.length; i++) {
      final b = blocks[i];
      if (b is! TextBlock || notePara.containsKey(i) || inLinkedNote.contains(i)) continue;
      var changed = false;
      final runs = <TextRun>[];
      for (final r in b.runs) {
        if (r.noteId != null) {
          runs.add(r);
          continue;
        }
        var at = 0;
        for (final m in _plainMarker.allMatches(r.text)) {
          final n = int.parse(m[1]!);
          final target = notePara.entries.where((e) => e.key > i && e.value == n).firstOrNull?.key;
          if (target == null) continue;
          if (m.start > at) runs.add(r.withText(r.text.substring(at, m.start)));
          runs.add(r.withText(m[0]!).withNote('p$target'));
          ranges['p$target'] = (target, target + 1);
          at = m.end;
          changed = true;
        }
        if (at < r.text.length) runs.add(at == 0 ? r : r.withText(r.text.substring(at)));
      }
      if (changed) blocks[i] = TextBlock(b.kind, runs, level: b.level);
    }
  }

  // Build notes; a note with no text left after its number isn't one.
  final notes = <String, Note>{};
  final markers = <String, String>{};
  var lastMarker = -1;
  for (var i = 0; i < blocks.length; i++) {
    final b = blocks[i];
    if (b is! TextBlock) continue;
    for (final r in b.runs) {
      if (r.noteId == null) continue;
      markers[r.noteId!] ??= r.text;
      lastMarker = i;
    }
  }
  for (final MapEntry(key: id, value: (start, end)) in ranges.entries) {
    final body = [
      for (var i = start; i < end; i++)
        if (blocks[i] case final TextBlock b) b,
    ];
    if (body.isNotEmpty) {
      final first = body.first;
      final stripped = [...first.runs];
      stripped[0] = stripped[0].withText(stripped[0].text.replaceFirst(_noteLabel, ''));
      body[0] = TextBlock(first.kind, stripped.where((r) => r.text.isNotEmpty).toList(), level: first.level);
      // Drop a back-link glyph left as text ("… ☜").
      final last = body.last;
      if (last.runs.isNotEmpty) {
        final runs = [...last.runs];
        runs[runs.length - 1] = runs.last.withText(runs.last.text.replaceFirst(_backLink, ''));
        body[body.length - 1] = TextBlock(last.kind, runs.where((r) => r.text.isNotEmpty).toList(), level: last.level);
      }
    }
    if (markers.containsKey(id) && body.any((b) => b.text.trim().isNotEmpty)) {
      notes[id] = Note(label: markers[id]!, body: body, blocks: (start, end));
    }
  }
  for (final MapEntry(key: id, value: body) in inline.entries) {
    final at = blocks.indexWhere((b) => b is TextBlock && b.runs.any((r) => r.noteId == id));
    notes[id] = Note(label: _inlineLabel, body: body, blocks: (at, at));
  }
  // Markers whose note didn't hold up become plain text again.
  for (var i = 0; i < blocks.length; i++) {
    final b = blocks[i];
    if (b is TextBlock && b.runs.any((r) => r.noteId != null && !notes.containsKey(r.noteId))) {
      blocks[i] = TextBlock(b.kind, [for (final r in b.runs) notes.containsKey(r.noteId) ? r : r.withNote(null)], level: b.level);
    }
  }

  // Hideable: note blocks after every marker and after the last story block,
  // plus a "TL Note:" heading right before them.
  final noteBlocks = <int>{for (final n in notes.values) for (var i = n.blocks.$1; i < n.blocks.$2; i++) i};
  var lastStory = -1;
  for (var i = 0; i < blocks.length; i++) {
    final b = blocks[i];
    if (noteBlocks.contains(i) || b is SceneBreak) continue;
    if (b is TextBlock && _notesHeading.hasMatch(b.text.trim())) continue;
    if (b is TextBlock && b.text.trim().isEmpty) continue;
    lastStory = i;
  }
  final hideable = <int>{
    for (final i in noteBlocks)
      if (i > lastMarker && i > lastStory) i,
  };
  if (hideable.isNotEmpty) {
    final first = hideable.reduce(math.min);
    final before = first - 1;
    // A "TL Note:" heading or a rule (scene break) right before the notes
    // goes with them.
    for (var i = before; i >= 0; i--) {
      final h = blocks[i];
      if (h is SceneBreak || (h is TextBlock && _notesHeading.hasMatch(h.text.trim()))) {
        hideable.add(i);
      } else {
        break;
      }
    }
    // Everything from the first hidden block on must be hideable (notes are a tail).
    for (var i = hideable.reduce(math.min); i < blocks.length; i++) {
      if (!hideable.contains(i) && blocks[i] is! SceneBreak) {
        hideable.removeWhere((h) => h < i);
      }
    }
  }
  return ChapterContent(blocks, notes: notes, hideable: hideable);
}
