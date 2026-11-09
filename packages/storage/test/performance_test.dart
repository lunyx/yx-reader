// Guards against the slow, per-row write patterns that hurt LNReader.
// Bounds are generous (CI machines vary); timings are printed.
import 'package:storage/storage.dart';
import 'package:test/test.dart';

import 'support.dart';

Future<Duration> timed(Future<void> Function() f) async {
  final sw = Stopwatch()..start();
  await f();
  return sw.elapsed;
}

void main() {
  test('large novel: 7,205 chapters', () async {
    final env = setUpDb();
    final lib = env.db.libraryDao;
    final id = await lib.upsertNovel(novelInput('/emperors-domination'));
    final list = chapters(7205);
    final insert = await timed(() => lib.replaceChapters(id, list));
    final markAll = await timed(() => lib.setRead(id, list.map((c) => c.path), read: true));
    final refresh = await timed(() => lib.replaceChapters(id, list));
    late List<ChapterWithState> loaded;
    final load = await timed(() async => loaded = await lib.watchChapters(id).first);
    print('7,205 chapters: insert $insert, mark all read $markAll, refresh $refresh, load with state $load');
    expect(loaded.where((c) => c.read), hasLength(7205));
    for (final d in [insert, markAll, refresh, load]) {
      expect(d, lessThan(const Duration(seconds: 3)));
    }
  });

  test('library of 200 novels × 1,000 chapters with counts', () async {
    final env = setUpDb();
    final lib = env.db.libraryDao;
    for (var n = 0; n < 200; n++) {
      final id = await lib.upsertNovel(novelInput('/n$n', name: 'Novel $n'));
      await lib.setInLibrary(id, true);
      final list = chapters(1000, prefix: '/n$n');
      await lib.replaceChapters(id, list);
      await lib.setRead(id, list.take(500).map((c) => c.path), read: true);
    }
    late List<LibraryNovel> library;
    final load = await timed(() async => library = await lib.watchLibrary().first);
    print('library 200 × 1,000: load with unread counts $load');
    expect(library, hasLength(200));
    expect(library.every((n) => n.unread == 500), isTrue);
    expect(load, lessThan(const Duration(seconds: 3)));
  });
}
