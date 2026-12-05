import 'package:storage/storage.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  group('re-keying chapters', remapTests);
  late TestEnv env;
  late LibraryDao lib;
  setUp(() {
    env = setUpDb();
    lib = env.db.libraryDao;
  });

  test('foreign keys are enforced', () async {
    final rows = await env.db.customSelect('PRAGMA foreign_keys').get();
    expect(rows.single.data.values.single, 1);
  });

  group('novels', () {
    test('library novels of a source: only those in the library, by title', () async {
      final b = await lib.upsertNovel(novelInput('/n/b', name: 'Bravo'));
      final a = await lib.upsertNovel(novelInput('/n/a', name: 'Alpha'));
      await lib.upsertNovel(novelInput('/n/c', name: 'Not added'));
      await lib.setInLibrary(b, true);
      await lib.setInLibrary(a, true);
      expect((await lib.libraryNovelsOf(novelInput('/x', name: 'x').pluginId)).map((n) => n.name), ['Alpha', 'Bravo']);
      expect(await lib.libraryNovelsOf('other-source'), isEmpty);
      await lib.setInLibrary(a, false);
      expect((await lib.libraryNovelsOf(novelInput('/x', name: 'x').pluginId)).map((n) => n.name), ['Bravo']);
    });

    test('upsert inserts once per source and refreshes metadata without touching user fields', () async {
      final id = await lib.upsertNovel(novelInput('/n/1', name: 'First'));
      await lib.setInLibrary(id, true);
      env.advance(const Duration(hours: 1));
      final again = await lib.upsertNovel(novelInput('/n/1', name: 'Renamed'));
      expect(again, id);
      final n = (await lib.novelById(id))!;
      expect((n.name, n.inLibrary), ('Renamed', true));
      expect(n.genres, ['Action']);
      expect(n.addedAt, DateTime.utc(2026, 11, 9, 12));
      expect(n.fetchedAt, DateTime.utc(2026, 11, 9, 13));
      expect(await lib.upsertNovel(novelInput('/n/1', plugin: 'other')), isNot(id));
    });
  });

  group('chapters and state', () {
    late String id;
    setUp(() async {
      id = await lib.upsertNovel(novelInput('/n/1'));
      await lib.replaceChapters(id, chapters(5));
    });

    test('refreshing the chapter list keeps reading state, including for removed chapters', () async {
      await lib.setRead(id, ['/c/0', '/c/4'], read: true);
      await lib.replaceChapters(id, chapters(4)); // /c/4 dropped by the source
      final list = await lib.watchChapters(id).first;
      expect(list.map((c) => c.read), [true, false, false, false]);
      expect((await lib.stateOf(id, '/c/4'))!.read, isTrue, reason: 'state survives removal');
    });

    test('chapters come back in list order whatever their sections are called', () async {
      await lib.replaceChapters(id, chapters(25, perPage: 10)); // pages 1..3; '10' must sort after '2'
      final list = (await lib.watchChapters(id).first).map((c) => c.chapter).toList();
      expect(list.map((c) => c.position), List.generate(25, (i) => i));
      expect((list.first.section, list.last.section), ('1', '3'));
    });

    test('unnamed ("1") and named sections mix by position: list, continue, mark previous read', () async {
      await lib.replaceChapters(id, const [
        ChapterInput(path: '/a', name: 'A', position: 0), // no section: stored as '1'
        ChapterInput(path: '/b', name: 'B', position: 1),
        ChapterInput(path: '/s1', name: 'S1', position: 2, section: 'Side Stories'),
        ChapterInput(path: '/s2', name: 'S2', position: 3, section: 'Side Stories'),
      ]);
      expect((await lib.watchChapters(id).first).map((c) => c.chapter.path), ['/a', '/b', '/s1', '/s2']);
      await lib.markPreviousRead(id, '/s2'); // spans sections
      expect((await lib.watchChapters(id).first).map((c) => c.read), [true, true, true, false]);
      await lib.setRead(id, ['/b'], read: true);
      await lib.resetProgress(id);
      await lib.setRead(id, ['/b'], read: true);
      expect(await lib.continueChapter(id), '/s1', reason: 'the chapter after /b is in the next section');
      await lib.savePosition(id, '/s1', const TextAnchor(offset: 1, length: 5, prefix: '', suffix: '', version: 1));
      expect((await lib.continueReading(id))!.chapterPath, '/s1', reason: 'furthest by position, not by section name');
    });

    test('mark previous read, bookmarks', () async {
      await lib.markPreviousRead(id, '/c/3');
      await lib.setBookmark(id, '/c/1', bookmarked: true);
      final list = await lib.watchChapters(id).first;
      expect(list.map((c) => c.read), [true, true, true, false, false]);
      expect(list.map((c) => c.bookmarked), [false, true, false, false, false]);
    });

    test('savePosition stores the anchor, stamps last read, and read is sticky', () async {
      await lib.savePosition(id, '/c/2', anchor, read: true);
      env.advance(const Duration(minutes: 5));
      const earlier = TextAnchor(offset: 10, length: 4000, prefix: 'p', suffix: 's');
      await lib.savePosition(id, '/c/2', earlier); // re-reading from the top
      final s = (await lib.stateOf(id, '/c/2'))!;
      expect(TextAnchor.fromRow(s), earlier, reason: 'position is last write wins');
      expect(s.read, isTrue, reason: 'read stays set');
      expect(s.lastReadAt, DateTime.utc(2026, 11, 9, 12, 5));
    });

    test('forwardOnly keeps the furthest spot in a chapter while the time of the last visit still moves on', () async {
      const far = TextAnchor(offset: 3000, length: 4000, prefix: 'far', suffix: 'far');
      const near = TextAnchor(offset: 100, length: 4000, prefix: 'near', suffix: 'near');
      const further = TextAnchor(offset: 3500, length: 4000, prefix: 'further', suffix: 'further');
      await lib.savePosition(id, '/c/2', near, forwardOnly: true); // the first spot is always saved
      await lib.savePosition(id, '/c/2', far, forwardOnly: true);
      env.advance(const Duration(minutes: 5));
      await lib.savePosition(id, '/c/2', near, forwardOnly: true); // scrolled back up, then left
      var s = (await lib.stateOf(id, '/c/2'))!;
      expect(TextAnchor.fromRow(s), far, reason: 'the furthest spot stays');
      expect(s.lastReadAt, DateTime.utc(2026, 11, 9, 12, 5), reason: 'but it was still read just now');
      await lib.savePosition(id, '/c/2', further, forwardOnly: true);
      expect(TextAnchor.fromRow((await lib.stateOf(id, '/c/2'))!), further, reason: 'reading on moves it');
      // The chapter's text changed (a different length): the old offset means nothing, so the new spot is saved.
      const edited = TextAnchor(offset: 50, length: 3900, prefix: 'e', suffix: 'e');
      await lib.savePosition(id, '/c/2', edited, forwardOnly: true);
      expect(TextAnchor.fromRow((await lib.stateOf(id, '/c/2'))!), edited);
    });

    test('continue reading is the furthest chapter opened, not the most recent', () async {
      expect(await lib.continueReading(id), isNull);
      await lib.savePosition(id, '/c/3', anchor);
      env.advance(const Duration(minutes: 1));
      await lib.savePosition(id, '/c/1', anchor); // peeked back at an earlier chapter
      expect((await lib.continueReading(id))!.chapterPath, '/c/3');
      await lib.savePosition(id, '/c/4', anchor);
      expect((await lib.continueReading(id))!.chapterPath, '/c/4');
    });

    test('the chapter list fetch time is set by fetching, not by re-sorting the stored list', () async {
      final t0 = env.time;
      expect(await lib.chapterListFetchedAt(id), t0, reason: 'the setup fetched it');
      env.advance(const Duration(hours: 3));
      await lib.replaceChapters(id, chapters(5), fetched: false); // a local re-sort
      expect(await lib.chapterListFetchedAt(id), t0);
      await lib.replaceChapters(id, chapters(6)); // fetched from the source
      expect(await lib.chapterListFetchedAt(id), t0.add(const Duration(hours: 3)));
    });

    test('started: any read mark or opened chapter, the same as Continue versus Start reading', () async {
      await lib.setInLibrary(id, true);
      Future<bool> started() async => (await lib.watchLibrary().first).single.started;
      expect(await started(), isFalse);
      expect(await lib.continueChapter(id), isNull);

      await lib.savePosition(id, '/c/0', anchor); // opened, nothing marked read
      expect(await started(), isTrue, reason: 'an opened chapter counts');
      expect(await lib.continueChapter(id), isNotNull, reason: 'and the button says Continue');

      await lib.resetProgress(id);
      expect(await started(), isFalse);
      expect(await lib.continueChapter(id), isNull);
      await lib.setRead(id, ['/c/2'], read: true); // marked read, never opened
      expect(await started(), isTrue);
      expect(await lib.continueChapter(id), isNotNull);
    });

    test('last read and newest chapter found times are reported for sorting', () async {
      await lib.setInLibrary(id, true);
      var n = (await lib.watchLibrary().first).single;
      expect(n.lastReadAt, isNull);
      expect(n.lastFoundAt, isNull);
      await lib.savePosition(id, '/c/1', anchor);
      await env.db.updatesDao.record(id, ['/c/2']);
      n = (await lib.watchLibrary().first).single;
      expect(n.lastReadAt, isNotNull);
      expect(n.lastFoundAt, isNotNull);
    });

    test('continue chapter: marked-read chapters count, opened chapter wins unless read ones are further', () async {
      expect(await lib.continueChapter(id), isNull, reason: 'Start reading');
      await lib.setRead(id, ['/c/0'], read: true); // marked read, never opened
      expect(await lib.continueChapter(id), '/c/1', reason: 'the chapter after the furthest read');
      await lib.savePosition(id, '/c/2', anchor); // opened further on
      expect(await lib.continueChapter(id), '/c/2', reason: 'resume where reading stopped');
      await lib.setRead(id, ['/c/2'], read: true); // finished it in the reader
      expect(await lib.continueChapter(id), '/c/2', reason: 'same chapter: keep the precise position');
      await lib.setRead(id, ['/c/3'], read: true); // read ahead elsewhere
      expect(await lib.continueChapter(id), '/c/4');
      await lib.setRead(id, ['/c/4'], read: true);
      expect(await lib.continueChapter(id), '/c/4', reason: 'all read: the last chapter');
    });

    test('marking a chapter unread forgets where it was read to, so Continue goes back', () async {
      await lib.setRead(id, ['/c/0'], read: true);
      await lib.savePosition(id, '/c/1', anchor); // reading here
      await lib.setRead(id, ['/c/3'], read: true); // a later chapter marked read by mistake
      await lib.savePosition(id, '/c/3', anchor); // and opened
      expect(await lib.continueChapter(id), '/c/3');

      await lib.setRead(id, ['/c/3'], read: false);
      expect(await lib.continueChapter(id), '/c/1', reason: 'back to where reading really is');
      final state = (await lib.stateOf(id, '/c/3'))!;
      expect(state.posOffset, isNull);
      expect(state.lastReadAt, isNull);
      expect((await lib.stateOf(id, '/c/1'))!.posOffset, isNotNull, reason: 'other chapters keep their spot');
    });

    test('reset progress forgets read marks, positions and history, keeps bookmarks', () async {
      await lib.setRead(id, ['/c/0', '/c/1'], read: true);
      await lib.savePosition(id, '/c/2', anchor);
      await lib.setBookmark(id, '/c/1', bookmarked: true);
      expect(await lib.continueChapter(id), isNotNull);

      await lib.resetProgress(id);
      final list = await lib.watchChapters(id).first;
      expect(list.where((c) => c.read), isEmpty);
      expect(list.map((c) => c.bookmarked), [false, true, false, false, false]);
      expect((await lib.stateOf(id, '/c/2'))!.posOffset, isNull);
      expect(await lib.continueChapter(id), isNull, reason: 'back to "Start reading"');
      expect((await lib.watchHistory().first).where((h) => h.novel.id == id), isEmpty);
    });

    test('continue reading falls back to the most recent when chapters are not cached', () async {
      await lib.savePosition(id, '/gone/1', anchor);
      env.advance(const Duration(minutes: 1));
      await lib.savePosition(id, '/gone/0', anchor);
      expect((await lib.continueReading(id))!.chapterPath, '/gone/0');
    });

    test('time spent accumulates', () async {
      await lib.addTimeSpent(id, '/c/0', const Duration(seconds: 30));
      await lib.addTimeSpent(id, '/c/0', const Duration(seconds: 45));
      expect((await lib.stateOf(id, '/c/0'))!.timeSpentMs, 75000);
    });
  });

  test('history lists the latest chapter per novel, newest first, and can be cleared', () async {
    final a = await lib.upsertNovel(novelInput('/a', name: 'A'));
    final b = await lib.upsertNovel(novelInput('/b', name: 'B'));
    await lib.replaceChapters(a, chapters(3, prefix: '/a'));
    await lib.savePosition(a, '/a/0', anchor);
    env.advance(const Duration(minutes: 1));
    await lib.savePosition(b, '/b/9', anchor); // not in any cached list
    env.advance(const Duration(minutes: 1));
    await lib.savePosition(a, '/a/2', anchor);
    final history = await lib.watchHistory().first;
    expect(history.map((h) => (h.novel.name, h.state.chapterPath, h.chapterName)),
        [('A', '/a/2', 'Chapter 3'), ('B', '/b/9', null)]);
    await lib.clearHistory(novelId: a);
    expect((await lib.watchHistory().first).map((h) => h.novel.name), ['B']);
  });

  test('library view counts unread and downloaded chapters and filters by category', () async {
    final a = await lib.upsertNovel(novelInput('/a', name: 'Alpha'));
    final b = await lib.upsertNovel(novelInput('/b', name: 'beta'));
    await lib.upsertNovel(novelInput('/c', name: 'Not in library'));
    for (final id in [a, b]) {
      await lib.setInLibrary(id, true);
    }
    await lib.replaceChapters(a, chapters(10, prefix: '/a'));
    await lib.setRead(a, ['/a/0', '/a/1', '/a/2'], read: true);
    await env.db.downloadsDao.recordDownload(
        novelId: a, chapterPath: '/a/5', filePath: 'f', sizeBytes: 10, origin: DownloadOrigin.manual);
    final cat = await env.db.categoriesDao.createCategory('Cultivation');
    await env.db.categoriesDao.setNovelCategories(b, {cat});

    final all = await lib.watchLibrary().first;
    expect(all.map((n) => (n.novel.name, n.total, n.unread, n.downloaded)),
        [('Alpha', 10, 7, 1), ('beta', 0, 0, 0)]);
    expect((await lib.watchLibrary(categoryId: cat).first).map((n) => n.novel.name), ['beta']);
    expect((await lib.watchLibrary(uncategorized: true).first).map((n) => n.novel.name), ['Alpha']);
  });

  test('watchers update when state changes', () async {
    final id = await lib.upsertNovel(novelInput('/n'));
    await lib.replaceChapters(id, chapters(2));
    final seen = <List<bool>>[];
    final sub = lib.watchChapters(id).listen((l) => seen.add(l.map((c) => c.read).toList()));
    await pumpEvents();
    await lib.setRead(id, ['/c/1'], read: true);
    await pumpEvents();
    await sub.cancel();
    expect(seen.first, [false, false]);
    expect(seen.last, [false, true]);
  });


  group('sections outside the chapter list', () {
    test('history and updates carry the chapter section and how many sections the novel has', () async {
      final id = await lib.upsertNovel(novelInput('/sec'));
      await lib.replaceChapters(id, const [
        ChapterInput(path: '/a', name: 'A', position: 0, section: 'Volume 1'),
        ChapterInput(path: '/b', name: 'B', position: 1, section: 'Volume 2'),
      ]);
      await lib.savePosition(id, '/b', const TextAnchor(offset: 1, length: 5, prefix: '', suffix: ''));
      await env.db.updatesDao.record(id, ['/b']);
      final h = (await lib.watchHistory().first).single;
      expect((h.chapterName, h.section, h.sectionCount), ('B', 'Volume 2', 2));
      final u = (await env.db.updatesDao.watchUpdates().first).single;
      expect((u.chapterName, u.section, u.sectionCount), ('B', 'Volume 2', 2));
    });
  });
}

Future<void> pumpEvents() => Future<void>.delayed(const Duration(milliseconds: 50));

void remapTests() {
  late TestEnv env;
  setUp(() => env = setUpDb());

  test('remapChapterPaths moves state, bookmarks, saved copies, their images and Updates entries; a taken target is left alone', () async {
    final lib = env.db.libraryDao;
    final d = env.db.downloadsDao;
    final id = await lib.upsertNovel(novelInput('/n'));
    await lib.replaceChapters(id, chapters(3));
    await lib.setRead(id, ['/old/1'], read: true);
    await lib.setBookmark(id, '/old/1', bookmarked: true);
    await lib.savePosition(id, '/old/2', const TextAnchor(offset: 5, length: 9, prefix: 'a', suffix: 'b'));
    await lib.setRead(id, ['/new/3'], read: true); // the target of the third already has its own state
    await lib.setRead(id, ['/old/3'], read: true);
    await d.recordDownload(novelId: id, chapterPath: '/old/1', filePath: 'f1', sizeBytes: 10, origin: DownloadOrigin.manual);
    await d.recordImage('img', 5);
    await d.linkImages(id, '/old/1', ['img']);
    await env.db.updatesDao.record(id, ['/old/1']);

    final moved = await lib.remapChapterPaths(id, {'/old/1': '/new/1', '/old/2': '/new/2', '/old/3': '/new/3', '/same': '/same'});
    expect(moved, 2, reason: '/old/3 stayed: its target was taken');
    final s1 = (await lib.stateOf(id, '/new/1'))!;
    expect((s1.read, s1.bookmark), (true, true));
    expect(await lib.stateOf(id, '/old/1'), isNull);
    expect((await lib.stateOf(id, '/new/2'))!.posOffset, 5, reason: 'the reading position moved');
    expect(await lib.stateOf(id, '/old/3'), isNotNull, reason: 'kept, as before');
    expect((await d.downloadOf(id, '/new/1'))!.filePath, 'f1');
    expect(await d.downloadOf(id, '/old/1'), isNull);
    await d.removeDownloads(id, ['/new/1']);
    expect((await d.unlinkedImages()).map((r) => r.key), ['img'], reason: 'the image link followed the chapter');
    expect((await env.db.updatesDao.watchUpdates().first).isEmpty, isTrue, reason: 'only chapters in the list show; the entry moved with the path');
  });
}
