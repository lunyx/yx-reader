import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/novel/novel_screen.dart';

ChapterWithState ch(String name, {double? number}) => ChapterWithState(
      ChapterRow(id: 0, novelId: 'n', path: '/$name', name: name, number: number, page: '1', position: 0),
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

  test('finds by chapter number field, then by number in the title, without partial matches', () {
    expect(findChapter(chapters, '4439'), 3);
    expect(findChapter(chapters, '12'), 1, reason: 'not "Chapter 123" or "Chapter 1"');
    expect(findChapter(chapters, '1'), 0);
    expect(findChapter(chapters, '123'), 2);
  });

  test('finds by title text', () {
    expect(findChapter(chapters, 'dao bone'), 2);
    expect(findChapter(chapters, 'side story'), 4);
    expect(findChapter(chapters, 'missing'), -1);
  });
}
