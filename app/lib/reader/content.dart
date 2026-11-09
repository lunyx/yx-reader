import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

/// A styled run of text inside a block.
class TextRun {
  const TextRun(this.text, {this.bold = false, this.italic = false, this.underline = false, this.strike = false, this.sup = false, this.sub = false, this.href});
  final String text;
  final bool bold, italic, underline, strike, sup, sub;
  final String? href;

  TextRun withText(String t) =>
      TextRun(t, bold: bold, italic: italic, underline: underline, strike: strike, sup: sup, sub: sub, href: href);
  bool sameStyle(TextRun o) =>
      bold == o.bold && italic == o.italic && underline == o.underline && strike == o.strike && sup == o.sup && sub == o.sub && href == o.href;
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
  const ImageBlock(this.src);
  final String src;
  @override
  String get text => '';
}

/// A chapter reduced to clean blocks. Its normalized text (block texts joined
/// with '\n') is what text anchors index into; see docs/architecture/local-data.md.
class ChapterContent {
  ChapterContent(this.blocks) {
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

  int get length => normalizedText.length;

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

/// Cleans a plugin's chapter HTML into blocks: keeps structure, drops site
/// styling, scripts, embeds and empty markup. [junkRules] removes matching
/// paragraphs (e.g. "read this on our site").
ChapterContent cleanChapter(String source, {List<RegExp> junkRules = const []}) {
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
    if (junkRules.any((r) => r.hasMatch(text))) return;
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
        out.add(ImageBlock(src));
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

  final doc = html.parseFragment(source);
  for (final n in doc.nodes) {
    walk(n, const TextRun(''), TextKind.paragraph, 0);
  }
  flush();
  while (out.isNotEmpty && out.last is SceneBreak) {
    out.removeLast();
  }
  return ChapterContent(out);
}
