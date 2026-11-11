import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/novel/novel_screen.dart';

ChapterWithState ch(int i, {bool read = false, bool downloaded = false}) => ChapterWithState(
      ChapterRow(id: i, novelId: 'n', path: '/$i', name: 'Chapter $i', section: '1', position: i),
      read
          ? ChapterStateRow(
              novelId: 'n', chapterPath: '/$i', read: true, bookmark: false, timeSpentMs: 0, orphaned: false, updatedAt: DateTime(2026))
          : null,
      downloaded: downloaded,
    );

void main() {
  // 1-2 read, 3 downloaded, 4-8 unread; 6 read out of order.
  final chapters = [
    ch(1, read: true), ch(2, read: true), ch(3, downloaded: true), ch(4), ch(5), ch(6, read: true), ch(7), ch(8),
  ];
  List<String> pick({bool all = false, int? count, String? from}) =>
      downloadSelection(chapters, all: all, count: count, fromPath: from).paths;

  test('next N: unread, not downloaded, starting at the furthest chapter reached', () {
    expect(pick(count: 2), ['/4', '/5'], reason: 'from the start when unread');
    expect(pick(count: 2, from: '/5'), ['/5', '/7']);
    expect(pick(count: 10, from: '/7'), ['/7', '/8']);
    expect(pick(count: 1, from: '/gone'), ['/4']);
  });

  test('unread and all ignore the reading position', () {
    expect(pick(from: '/7'), ['/4', '/5', '/7', '/8']);
    expect(pick(all: true, from: '/7'), ['/1', '/2', '/4', '/5', '/6', '/7', '/8']);
  });

  test('locked chapters are skipped and counted, and count toward "next N"', () {
    final list = [
      for (var i = 1; i <= 4; i++)
        ChapterWithState(ChapterRow(id: i, novelId: 'n', path: '/$i', name: 'Chapter $i${i >= 3 ? ' 🔒' : ''}', section: '1', position: i), null,
            downloaded: false),
    ];
    final next3 = downloadSelection(list, count: 3);
    expect(next3.paths, ['/1', '/2']);
    expect(next3.locked, 1);
    final all = downloadSelection(list, all: true);
    expect(all.paths, ['/1', '/2']);
    expect(all.locked, 2);
  });
}
