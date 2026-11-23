import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/reader/content.dart';
import 'package:yx_reader/tts/pronunciations.dart';
import 'package:yx_reader/tts/spoken_text.dart';

void main() {
  TextBlock p(String text) => TextBlock(TextKind.paragraph, [TextRun(text)]);

  test('sentences split at . ! ? and … with closing quotes, not after abbreviations, initials or in numbers', () {
    expect(sentences('He came. "Who?" she asked! It cost 3.5 coins… Then Mr. Li left.'),
        ['He came.', '"Who?"', 'she asked!', 'It cost 3.5 coins…', 'Then Mr. Li left.']);
    expect(sentences('J. K. wrote it. Done'), ['J. K. wrote it.', 'Done']);
    expect(sentences(''), isEmpty);
  });

  test('a very long sentence is cut at a comma, else at a space, under the limit', () {
    final long = List.filled(300, 'word,').join(' ');
    final parts = sentences(long);
    expect(parts.length, greaterThan(1));
    expect(parts.every((s) => s.length <= maxUtterance), isTrue);
    expect(parts.join(' '), long);
  });

  test('sentence ranges point at the displayed text, spaces around them left out', () {
    const text = '  First one.   Second one!  ';
    final ranges = sentenceRanges(text);
    expect([for (final (a, z) in ranges) text.substring(a, z)], ['First one.', 'Second one!']);
  });

  test('spoken sentences keep their place in the displayed text but say it without markers, respelled', () {
    final block = TextBlock(TextKind.paragraph, [
      const TextRun('Li Qi Ye'),
      const TextRun('[1]', noteId: '1'),
      const TextRun(' bowed. His qi [2] rose.'),
    ]);
    final s = spokenSentences(block, pronunciations: Pronunciations([(written: 'Li Qi Ye', sayAs: 'Lee Chee Yeh'), (written: 'qi', sayAs: 'chee')]));
    expect(s.map((x) => x.text), ['Lee Chee Yeh bowed.', 'His chee rose.']);
    expect(block.text.substring(s[0].start, s[0].end), 'Li Qi Ye[1] bowed.', reason: 'the highlight covers what is shown');
    expect(block.text.substring(s[1].start, s[1].end), 'His qi [2] rose.');
  });

  test('from a position: earlier sentences left out, the one it falls in starts at the word there', () {
    final block = p('First sentence here. The second sentence is longer. Third.');
    final at = block.text.indexOf('ond sentence'); // inside "second"
    final s = spokenSentences(block, from: at);
    expect(s.map((x) => x.text), ['second sentence is longer.', 'Third.']);
    expect(block.text.substring(s.first.start, s.first.end), 'second sentence is longer.');
    expect(spokenSentences(block, from: block.text.indexOf('The')).first.text, 'The second sentence is longer.', reason: 'at a sentence start: the whole sentence');
  });

  test('sentences with nothing to say are left out ("…", "—"); other scripts and numbers count', () {
    expect(spokenSentences(p('…. He paused. — ')).map((s) => s.text), ['He paused.']);
    expect(spokenSentences(p('…')), isEmpty);
    expect(spokenSentences(p('李七夜。 42!')).map((s) => s.text), ['李七夜。', '42!']);
  });

  test('paragraphs start at the given block, skip images, scene breaks, markers and hidden notes', () {
    final content = ChapterContent([
      p('Before. Skipped.'),
      TextBlock(TextKind.paragraph, [const TextRun('One'), const TextRun('[1]', noteId: '1'), const TextRun(' two. Three [2] four.')]),
      const ImageBlock('cover.jpg'),
      const SceneBreak(),
      TextBlock(TextKind.heading, [const TextRun('Chapter 2')], level: 2),
      p('[1] A note.'),
    ]);
    final paragraphs = paragraphsFrom(content, fromBlock: 1, skip: {5});
    expect(paragraphs.map((x) => x.block), [1, 4]);
    expect(paragraphs.map((x) => x.sentences.map((s) => s.text).toList()), [
      ['One two.', 'Three four.'],
      ['Chapter 2'],
    ]);
  });

  test('invisible and control characters are dropped (they break online voices)', () {
    final block = TextBlock(TextKind.paragraph, [const TextRun('Zero\u200Bwidth\uFEFF and\u0007 bell\u202E.')]);
    expect(spokenText(block), 'Zerowidth and bell.');
  });

  group('online requests', () {
    Future<List<List<ChunkPiece>>> all(List<List<String>> paragraphs, {required int max, int from = 0}) async {
      final chunker = RequestChunker((i) async => i < paragraphs.length ? paragraphs[i] : null, max: max, from: from);
      return [for (List<ChunkPiece>? c = await chunker.next(); c != null; c = await chunker.next()) c];
    }

    test('the first paragraph goes alone, then short ones are merged up to the limit', () async {
      final chunks = await all([['First.'], ['"Yes."'], ['"No."'], ['A' * 50], ['B' * 50]], max: 70);
      expect(chunks.map((c) => c.map((p) => p.paragraph).toList()), [[0], [1, 2, 3], [4]]);
      expect(chunkText(chunks[1]), '"Yes."\n"No."\n${'A' * 50}');
    });

    test('a paragraph far over the limit is cut into sentence groups that remember their first sentence', () async {
      final long = List.filled(40, 'This is a sentence.'); // 799 chars as one paragraph
      final chunks = await all([['Start.'], ['x' * 150], long, ['End.']], max: 100);
      expect(chunks[1].single.sentences, ['x' * 150]);
      final pieces = [for (final c in chunks) ...c.where((p) => p.paragraph == 2)];
      expect(pieces.length, greaterThan(1));
      expect(pieces.every((p) => p.sentences.join(' ').length <= 100), isTrue);
      expect(pieces.expand((p) => p.sentences).toList(), long);
      expect([for (var i = 1; i < pieces.length; i++) pieces[i].firstSentence == pieces[i - 1].firstSentence + pieces[i - 1].sentences.length].every((b) => b), isTrue);
      expect(chunks.last.single.paragraph, 3);
    });

    test('at the start requests grow: one paragraph, about 250, about 500, then the full limit', () async {
      final chunks = await all([for (var i = 0; i < 60; i++) ['${'w' * 95} $i.']], max: 1000); // ~99 chars each
      final sizes = chunks.map((c) => chunkText(c).length).toList();
      expect(chunks.first.length, 1);
      expect(sizes[1], inInclusiveRange(150, 250));
      expect(sizes[2], inInclusiveRange(400, 500));
      expect(sizes[3], inInclusiveRange(900, 1000));
    });

    test('starting part-way: the first request is the start paragraph alone', () async {
      final chunks = await all([['A.'], ['B.'], ['C.'], ['D.']], max: 100, from: 2);
      expect(chunks.map((c) => c.map((p) => p.paragraph).toList()), [[2], [3]]);
    });

    test('paragraphs are only read as requests need them', () async {
      final asked = <int>[];
      final chunker = RequestChunker((i) async {
        asked.add(i);
        return i < 1000 ? ['Paragraph $i.'] : null;
      }, max: 40);
      await chunker.next();
      await chunker.next();
      expect(asked.reduce((a, b) => a > b ? a : b), lessThan(10), reason: 'two requests, not the whole script');
    });
  });

  group('sentence timings from word timings', () {
    final pieces = <ChunkPiece>[
      (paragraph: 4, firstSentence: 0, sentences: ['Lee bowed.', 'He left.']),
      (paragraph: 5, firstSentence: 0, sentences: ['Rain fell.']),
    ];
    Duration ms(int v) => Duration(milliseconds: v);
    int ticks(int msValue) => msValue * 10000;

    test('each sentence starts at its first word; paragraphs and sentence numbers carried through', () {
      final marks = speechMarks(pieces, [('Lee', ticks(50)), ('bowed', ticks(400)), ('He', ticks(1200)), ('left', ticks(1500)), ('Rain', ticks(2600)), ('fell', ticks(2900))]);
      expect(marks.where((m) => m.word == 0).map((m) => (m.paragraph, m.sentence, m.time)), [(4, 0, Duration.zero), (4, 1, ms(1200)), (5, 0, ms(2600))]);
    });

    test('a sentence whose words did not match starts with the one before; times never go back', () {
      final marks = speechMarks(pieces, [('Lee', ticks(50)), ('bowed', ticks(400)), ('Rain', ticks(2600))]);
      expect(marks.where((m) => m.word == 0).map((m) => m.time), [Duration.zero, Duration.zero, ms(2600)]);
    });

    test('a word that appears earlier is matched in order, not at its first occurrence', () {
      final p = <ChunkPiece>[(paragraph: 0, firstSentence: 0, sentences: ['He ran.', 'He hid.'])];
      final marks = speechMarks(p, [('He', 0), ('ran', ticks(300)), ('He', ticks(900)), ('hid', ticks(1200))]);
      expect(marks.where((m) => m.word == 0).map((m) => m.time), [Duration.zero, ms(900)]);
    });

    test('each word after a sentence\'s first gets a mark with its index, in time order', () {
      final marks = speechMarks(pieces, [('Lee', ticks(50)), ('bowed', ticks(400)), ('He', ticks(1200)), ('left', ticks(1500)), ('Rain', ticks(2600)), ('fell', ticks(2900))]);
      expect(marks.map((m) => (m.paragraph, m.sentence, m.word, m.time)), [
        (4, 0, 0, Duration.zero),
        (4, 0, 1, ms(400)),
        (4, 1, 0, ms(1200)),
        (4, 1, 1, ms(1500)),
        (5, 0, 0, ms(2600)),
        (5, 0, 1, ms(2900)),
      ]);
    });
  });

  group('resuming at a word', () {
    test('wordsBefore counts the words that start before an offset', () {
      expect(wordsBefore('He left — quickly.', 0), 0);
      expect(wordsBefore('He left — quickly.', 3), 1);
      expect(wordsBefore('He left — quickly.', 10), 2); // the dash isn't a word
    });

    test('wordStart finds the word in the displayed text', () {
      const text = 'Lee bowed. He left the hall.';
      const sentence = (start: 11, end: 28, text: 'He left the hall.');
      expect(wordStart(text, sentence, 0), 11);
      expect(wordStart(text, sentence, 2), text.indexOf('the'));
    });

    test('a respelling that changes the word count falls back to the sentence start', () {
      const text = 'He reached Lv. 5 today.';
      const sentence = (start: 0, end: 23, text: 'He reached Level five today.'); // same count: 5 words
      expect(wordStart(text, sentence, 4), text.indexOf('today'));
      const split = (start: 0, end: 23, text: 'He reached level number five today.'); // 6 words said
      expect(wordStart(text, split, 4), 0);
    });
  });
}
