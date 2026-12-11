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

  group('chapter notes', () {
    List<String> texts(ChapterContent c, {bool hide = true}) =>
        [for (var i = 0; i < c.blocks.length; i++) if (!(hide && c.hideable.contains(i))) c.blocks[i].text];
    Map<String, String> markers(ChapterContent c) => {
          for (final b in c.blocks.whereType<TextBlock>())
            for (final r in b.runs)
              if (r.noteId != null) r.text: c.notes[r.noteId]!.text,
        };

    test('Wuxia World: linked notes, numbering restarting in a merged chapter, back-link icons dropped', () {
      final c = cleanChapter('''
        <p><span id="footnote-ref-a"><span>Seven nights after birth.&nbsp;</span><a href="#footnote-a">[1]</a></span></p>
        <p><span id="footnote-ref-b"><span>Emperor Fei and Xue Xi.</span><a href="#footnote-b">[2]</a></span></p>
        <p>Chapter two begins.</p>
        <p><span id="footnote-ref-c"><span>Where is Ta Kong?</span><a href="#footnote-c">[1]</a></span></p>
        <p>The end.</p>
        <div id="footnote-a"><p>1. Qi meaning seven, Ye meaning night <a href="#footnote-ref-a"><i class="fa fa-hand-o-left"></i></a></p></div>
        <div id="footnote-b"><p>2. Fei = fly, Xue Xi = Blood Seal. <a href="#footnote-ref-b"><i class="fa"></i></a></p></div>
        <div id="footnote-c"><p>1.  Ta Kong = Space Trample <a href="#footnote-ref-c"><i class="fa"></i></a></p></div>''');
      expect(c.notes.values.map((n) => (n.label, n.text)), [
        ('[1]', 'Qi meaning seven, Ye meaning night'),
        ('[2]', 'Fei = fly, Xue Xi = Blood Seal.'),
        ('[1]', 'Ta Kong = Space Trample'),
      ]);
      expect(texts(c), ['Seven nights after birth. [1]', 'Emperor Fei and Xue Xi.[2]', 'Chapter two begins.', 'Where is Ta Kong?[1]', 'The end.']);
      expect(texts(c, hide: false).skip(5), ['1. Qi meaning seven, Ye meaning night', '2. Fei = fly, Xue Xi = Blood Seal.', '1. Ta Kong = Space Trample'],
          reason: 'notes stay in the text (and anchors) when not hidden');
    });

    test('AllNovelFull: plain [n] markers pair with the next [n] note paragraph', () {
      final c = cleanChapter('''
        <p>He cried for seven days and seven nights.[1]</p>
        <p>They called him San Gui Ye.[2] He smiled.</p>
        <p>Last story line.</p>
        <p>[1] Qi meaning seven, Ye meaning night</p>
        <p>[2] San – Three, Gui – Demon/Ghost, Ye -Master/Old-man </p>''');
      expect(markers(c), {'[1]': 'Qi meaning seven, Ye meaning night', '[2]': 'San – Three, Gui – Demon/Ghost, Ye -Master/Old-man'});
      expect(texts(c), ['He cried for seven days and seven nights.[1]', 'They called him San Gui Ye.[2] He smiled.', 'Last story line.']);
      final p = c.blocks[1] as TextBlock;
      expect(p.runs.map((r) => (r.text, r.noteId != null)), [('They called him San Gui Ye.', false), ('[2]', true), (' He smiled.', false)]);
    });

    test('AllNovelFull ch 4460: a [1] marker pairs with a "1." note after a rule; the back-link glyph is dropped', () {
      final c = cleanChapter('''
        <p>It had much more than just the ruins. <span>[1]</span></p>
        <p>Regardless of the answer, no one had a problem with this title.</p>
        <p>After a long trek, he finally stopped.</p>
        <hr><p>1. This is more of a Chinese passage, doesn’t make sense in English ☜</p>''');
      expect(markers(c), {'[1]': 'This is more of a Chinese passage, doesn’t make sense in English'});
      expect(texts(c), ['It had much more than just the ruins. [1]', 'Regardless of the answer, no one had a problem with this title.',
          'After a long trek, he finally stopped.']);
    });

    test('AllNovelFull ch 5098: a watermark id line after the notes is dropped, so the notes still pair', () {
      final c = cleanChapter('''
        <p>This turned the tide of the battle. [1]</p>
        <p>More help arrived for The People. [2]</p>
        <p>Last story line.</p>
        <p>1. This is a tough one without more context. ☜</p>
        <p>2. Usually Immortal Emperors have two words in their title. ☜</p>
        <p>62e886631a93af4356fc7a46</p>''');
      expect(markers(c), {'[1]': 'This is a tough one without more context.', '[2]': 'Usually Immortal Emperors have two words in their title.'});
      expect(texts(c), ['This turned the tide of the battle. [1]', 'More help arrived for The People. [2]', 'Last story line.']);
      expect(texts(c, hide: false).last, startsWith('2. '), reason: 'the id line is gone');
    });

    test('AllNovelFull ch 5100: an inline [Ref]…[/ref] note collapses to a [note] marker in place; the [1] keeps its own note', () {
      final c = cleanChapter('''
        <p>“Primal Ancestor.” Li Qiye told her after a short pause. [1]</p>
        <p>She didn’t ask more questions. [Ref] The lore can be <i>often</i> vague. I will explain it in a footnote when necessary[/ref]</p>
        <p>***</p>
        <p>Meanwhile, the lower continents were still dealing with the aftermath.</p>
        <p>1. Primal Ancestor is a title. ☜</p>
        <p>62e886631a93af4356fc7a46</p>''');
      expect(markers(c), {
        '[1]': 'Primal Ancestor is a title.',
        '[note]': 'The lore can be often vague. I will explain it in a footnote when necessary',
      });
      expect(texts(c), ['“Primal Ancestor.” Li Qiye told her after a short pause. [1]', 'She didn’t ask more questions. [note]', '',
          'Meanwhile, the lower continents were still dealing with the aftermath.'], reason: 'the scene break is an empty block');
      final note = c.notes.values.firstWhere((n) => n.label == '[note]').body.single;
      expect(note.runs.map((r) => (r.text, r.italic)), [('The lore can be ', false), ('often', true), (' vague. I will explain it in a footnote when necessary', false)]);
    });

    test('inline [ref] notes: any case, several per chapter, an empty one dropped', () {
      final c = cleanChapter('<p>He nodded[ref]A bow, really.[/ref] and left.</p><p>Then [REF]Second.[/REF] more.</p><p>Calm [ref] [/ref] again.</p>');
      expect(c.notes.values.map((n) => (n.label, n.text)), [('[note]', 'A bow, really.'), ('[note]', 'Second.')]);
      expect(texts(c), ['He nodded[note] and left.', 'Then [note] more.', 'Calm again.']);
      expect(c.hideable, isEmpty);
    });

    test('a watermark id line is dropped; hex-looking words and numbers are kept', () {
      final c = cleanChapter('<p>Text.</p><p>62e886631a93af4356fc7a46</p><p>deadbeefdeadbeefdeadbeef</p><p>123456789012345678901234</p>');
      expect(c.blocks.map((b) => b.text), ['Text.', 'deadbeefdeadbeefdeadbeef', '123456789012345678901234']);
    });

    test('a numbered list inside the story is never taken for notes', () {
      final c = cleanChapter('''
        <p>He listed his demands.[1]</p>
        <p>1. Bring me the sword.</p>
        <p>2. Bring me the bell.</p>
        <p>The elders trembled.</p>''');
      expect(c.notes, isEmpty);
      expect(c.hideable, isEmpty);
    });

    test('a "TL Note:" heading before hidden notes is hidden with them', () {
      final c = cleanChapter('<p>Text.[1]</p><p>TL Note:</p><p>[1] The note.</p>');
      expect(texts(c), ['Text.[1]']);
    });

    test('unreferenced notes, notes before their marker and notes amid the story stay visible', () {
      final c = cleanChapter('''
        <p>[1] A numbered line in the story.</p>
        <p>Text with a marker.[1]</p>
        <p>[2] Unreferenced note.</p>
        <p>More story after it.[3]</p>
        <p>[3] Real note.</p>''');
      expect(markers(c), {'[3]': 'Real note.'});
      expect(c.notes.values.map((n) => n.text), ['Real note.'], reason: '[1] has no "[1]" paragraph after it');
      expect(texts(c), ['[1] A numbered line in the story.', 'Text with a marker.[1]', '[2] Unreferenced note.', 'More story after it.[3]']);
    });

    test('a note that is only a number, or a link to a non-note, is not a note', () {
      final c = cleanChapter('''
        <p>Text.<a href="#n1">[1]</a> And <a href="#top">top</a>.</p>
        <div id="n1"><p>1. <a href="#back">↩</a></p></div>''');
      expect(c.notes, isEmpty);
      expect(c.hideable, isEmpty);
      expect((c.blocks.first as TextBlock).runs.every((r) => r.noteId == null), isTrue);
    });

    test('progress length stops before hidden notes', () {
      final c = cleanChapter('<p>abc[1]</p><p>[1] note</p>');
      expect(c.readableLength, 'abc[1]'.length);
      expect(c.length, 'abc[1]\n[1] note'.length);
    });
  });
}
