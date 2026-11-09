import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/reader/content.dart';

void main() {
  test('keeps structure and inline styles, drops site markup', () {
    final c = cleanChapter('''
      <div class="chapter" style="color:red"><script>ads()</script>
        <h3>Chapter 1: The Return</h3>
        <p>  He   <b>smiled</b>, then <i>left</i>.</p>
        <p>&nbsp;</p><p>***</p><div>Line one<br>Line two<br><br></div>
        <iframe src="x"></iframe><img src="https://img/x.png">
      </div>''');
    final texts = c.blocks.map((b) => switch (b) { TextBlock(:final text) => text, SceneBreak() => '<break>', ImageBlock(:final src) => '<img $src>' }).toList();
    expect(texts, ['Chapter 1: The Return', 'He smiled, then left.', '<break>', 'Line one', 'Line two', '<img https://img/x.png>']);
    final p = c.blocks[1] as TextBlock;
    expect(p.runs.map((r) => (r.text, r.bold, r.italic)), [('He ', false, false), ('smiled', true, false), (', then ', false, false), ('left', false, true), ('.', false, false)]);
    expect((c.blocks.first as TextBlock).kind, TextKind.heading);
  });

  test('normalized text and locate', () {
    final c = cleanChapter('<p>abc</p><p>defg</p><hr><p>hi</p>');
    expect(c.normalizedText, 'abc\ndefg\n\nhi');
    expect(c.locate(0), (0, 0));
    expect(c.locate(5), (1, 1));
    expect(c.locate(11), (3, 1));
  });

  test('junk rules remove matching paragraphs', () {
    final c = cleanChapter('<p>Real text.</p><p>Read the latest chapters at example.com</p>', junkRules: [RegExp(r'example\.com')]);
    expect(c.blocks.map((b) => b.text), ['Real text.']);
  });
}
