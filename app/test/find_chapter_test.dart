import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/novel/novel_screen.dart';

ChapterWithState ch(String name, {double? number}) => ChapterWithState(
      ChapterRow(id: 0, novelId: 'n', path: '/$name', name: name, number: number, section: '1', position: 0),
      null,
      downloaded: false,
    );

void main() {
  final chapters = [
    ch('Chapter 1 : Three Demon Master (1)'),
    ch('Chapter 12 : Cleansing Incense'),
    ch('Chapter 123: Dao Bone'),
    ch('Chapter 4439: Dao Bone', number: 4439),
    ch('Side story 2'),
  ];

  test('finds by number in the title, then the number field, without partial matches', () {
    expect(findChapter(chapters, '4439'), 3);
    expect(findChapter(chapters, '12'), 1, reason: 'not "Chapter 123" or "Chapter 1"');
    expect(findChapter(chapters, '1'), 0);
    expect(findChapter(chapters, '123'), 2);
  });

  test("Wuxia World: the number field is the list position (shifted by side stories); the title wins", () {
    final ww = [
      for (var i = 1; i <= 3; i++) ch('Side Story $i', number: i.toDouble()),
      for (var i = 1; i <= 5; i++) ch('Chapter $i: Title', number: i + 3.0),
    ];
    expect(ww[findChapter(ww, '2')].chapter.name, 'Chapter 2: Title');
    expect(ww[findChapter(ww, '5')].chapter.name, 'Chapter 5: Title');
  });

  test('"Ch." and "Episode" labels count; a bare number in a title is the fallback', () {
    final list = [ch('Side Story 7'), ch('Ch. 7 - The Gate'), ch('Episode 8'), ch('Interlude 9')];
    expect(findChapter(list, '7'), 1);
    expect(findChapter(list, '8'), 2);
    expect(findChapter(list, '9'), 3);
  });

  test('finds by title text', () {
    expect(findChapter(chapters, 'dao bone'), 2);
    expect(findChapter(chapters, 'side story'), 4);
    expect(findChapter(chapters, 'missing'), -1);
  });
}
