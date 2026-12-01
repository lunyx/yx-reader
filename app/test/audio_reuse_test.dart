import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/tts/speech_engine.dart';

/// Fetched audio played again after a jump, a skip or a resume: what [planReuse] picks.
void main() {
  Duration ms(int v) => Duration(milliseconds: v);
  AudioMark mark(int p, int s, int w, int t) => (at: (paragraph: p, sentence: s, word: w), time: ms(t));

  // An earlier reading (run 1) kept two parts: paragraphs 10-11, then 12.
  KeptAudio first({int run = 1}) => (
        run: run,
        pieces: [
          (paragraph: 10, firstSentence: 0, sentences: ['A one.', 'A two.']),
          (paragraph: 11, firstSentence: 0, sentences: ['B one.']),
        ],
        marks: [mark(10, 0, 0, 0), mark(10, 0, 1, 500), mark(10, 1, 0, 1000), mark(11, 0, 0, 2000)],
      );
  KeptAudio second({int run = 1}) => (run: run, pieces: [(paragraph: 12, firstSentence: 0, sentences: ['C one.'])], marks: [mark(12, 0, 0, 0)]);
  Future<List<String>?> Function(int) reading(List<List<String>> paragraphs) =>
      (i) async => i < paragraphs.length ? paragraphs[i] : null;

  test('a reading starting at a kept paragraph plays it from there, and follows on into the next kept part', () async {
    final plan = await planReuse([first(), second()], reading([['B one.'], ['C one.'], ['D one.']]), 0);
    expect(plan, isNotNull);
    expect(plan!.parts.map((p) => (p.kept, p.start)), [(0, ms(2000)), (1, Duration.zero)]);
    expect(plan.next, 2, reason: 'D is fetched');
    expect(plan.parts[1].map((paragraph: 12, sentence: 0, word: 0)), (paragraph: 1, sentence: 0, word: 0));
  });

  test('resuming mid-sentence starts at the word\'s timing; marks are in the new reading\'s terms', () async {
    // Resumed at word 1 of "A one.": the reading's first paragraph starts with "one.".
    final plan = await planReuse([first(), second()], reading([['one.', 'A two.'], ['B one.']]), 0);
    expect(plan!.parts.first.start, ms(500));
    expect(plan.parts.first.map((paragraph: 10, sentence: 0, word: 1)), (paragraph: 0, sentence: 0, word: 0));
    expect(plan.parts.first.map((paragraph: 10, sentence: 1, word: 0)), (paragraph: 0, sentence: 1, word: 0));
    expect(plan.parts.first.map((paragraph: 11, sentence: 0, word: 0)), (paragraph: 1, sentence: 0, word: 0));
  });

  test('following stops where the text differs; fetching takes over there', () async {
    final plan = await planReuse([first(), second()], reading([['B one.'], ['C changed.']]), 0);
    expect(plan!.parts.length, 1);
    expect(plan.next, 1);
  });

  test('audio from another reading is not followed, even if it would fit', () async {
    final plan = await planReuse([first(), second(run: 2)], reading([['B one.'], ['C one.']]), 0);
    expect(plan!.parts.length, 1);
    expect(plan.next, 1);
  });

  test('nothing kept says the first paragraph: no reuse', () async {
    expect(await planReuse([first(), second()], reading([['Z one.']]), 0), isNull);
  });
}
