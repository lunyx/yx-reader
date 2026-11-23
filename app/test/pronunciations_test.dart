import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/tts/pronunciations.dart';

void main() {
  test('whole words and phrases, ignoring case, the longest first', () {
    final p = Pronunciations([
      (written: 'Li', sayAs: 'Lee'),
      (written: 'Li Qi Ye', sayAs: 'Lee Chee Yeh'),
      (written: 'qi', sayAs: 'chee'),
    ]);
    expect(p.apply('Li Qi Ye bowed. li stayed; his qi rose.'), 'Lee Chee Yeh bowed. Lee stayed; his chee rose.');
    expect(p.apply('A lion quietly limped.'), 'A lion quietly limped.', reason: 'not inside other words');
    expect(p.apply('"Li!" she cried.'), '"Lee!" she cried.', reason: 'next to punctuation and quotes');
  });

  test("a novel's entry overrides the global one written the same way", () {
    final p = Pronunciations.merged(
      [(written: 'Ye', sayAs: 'Yeah'), (written: 'dantian', sayAs: 'dahn tyen')],
      [(written: 'ye', sayAs: 'Yeh')],
    );
    expect(p.apply('Ye opened his dantian.'), 'Yeh opened his dahn tyen.');
  });

  test('no entries leaves the text alone; blank entries are ignored', () {
    expect(Pronunciations.empty.apply('Li Qi Ye'), 'Li Qi Ye');
    expect(Pronunciations([(written: '  ', sayAs: 'x')]).apply('a b'), 'a b');
  });

  test('characters that mean something in a pattern are matched literally', () {
    final p = Pronunciations([(written: 'C++', sayAs: 'C plus plus'), (written: 'Mr. X', sayAs: 'Mister Ex')]);
    expect(p.apply('Mr. X wrote C++ code.'), 'Mister Ex wrote C plus plus code.');
  });

  test('stored and read back; malformed stored values are skipped', () {
    final entries = [(written: 'Li Qi Ye', sayAs: 'Lee Chee Yeh')];
    expect(Pronunciations.fromJson(Pronunciations.toJson(entries)), entries);
    expect(Pronunciations.fromJson([{'written': 'a'}, 'junk', 3, {'written': 'b', 'sayAs': 'bee'}]), [(written: 'b', sayAs: 'bee')]);
    expect(Pronunciations.fromJson(null), isEmpty);
  });
}
