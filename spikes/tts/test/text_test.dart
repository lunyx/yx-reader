import 'package:flutter_test/flutter_test.dart';
import 'package:tts_bench/bench.dart';

void main() {
  const p = Pauses(comma: 0.2, clause: 0.3, sentence: 0.5, paragraph: 1.0);

  test('a paragraph is cut after its punctuation, with the pause for each kind; the last piece gets the paragraph pause', () {
    expect(pieces('Hello, world. How are you? Fine; thanks!', p), [
      ('Hello,', 0.2),
      ('world.', 0.5),
      ('How are you?', 0.5),
      ('Fine;', 0.3),
      ('thanks!', 1.0),
    ]);
  });

  test('a stop inside a number, an abbreviation or a word is not a sentence end', () {
    expect(pieces('Mr. Li paid 3.5 coins to Dr. Zhang at 5:30 sharp.', p), [('Mr. Li paid 3.5 coins to Dr. Zhang at 5:30 sharp.', 1.0)]);
  });

  test('quotes stay with their sentence; ellipses and dashes are clause pauses', () {
    expect(pieces('“Baa baa… baa baa.” He ran—fast—home.', p), [
      ('“Baa baa…', 0.3),
      ('baa baa.”', 0.5),
      ('He ran—', 0.3),
      ('fast—', 0.3),
      ('home.', 1.0),
    ]);
  });

  test('a piece with nothing to say only lengthens the wait before it; no punctuation is one piece', () {
    expect(pieces('Wait. — Go.', p), [('Wait.', 0.5), ('Go.', 1.0)]);
    expect(pieces('no punctuation at all', p), [('no punctuation at all', 1.0)]);
    expect(pieces('', p), isEmpty);
  });

  test('names are respelled: longest first, whole words only, possessives too; lines without = are ignored', () {
    const rules = 'Li Qi Ye = Lee Chee Yeh\nQi = Chee\nnonsense line\nZhang Da Hu = Jahng Dah Hoo';
    expect(respell('Li Qi Ye met Zhang Da Hu. Li Qi Ye’s Qi was low; Qiu stayed.', rules), 'Lee Chee Yeh met Jahng Dah Hoo. Lee Chee Yeh’s Chee was low; Qiu stayed.');
    expect(respell('unchanged', ''), 'unchanged');
  });
}
