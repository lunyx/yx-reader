import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/app_log.dart';
import 'package:yx_reader/library/library_updater.dart';
import 'package:yx_reader/settings/app_settings.dart';

/// Every library novel is checked (the default skips ones you haven't started).
const everything = UpdateSettings(skipNotStarted: false);

void main() {
  late AppDatabase db;
  var clock = DateTime(2026, 11, 10, 12);

  setUp(() async {
    db = AppDatabase.memory();
    clock = DateTime(2026, 11, 10, 12);
  });
  tearDown(() => db.close());

  /// [installed]: the novel's source is installed (a novel can outlive its source).
  Future<String> addNovel(String plugin, String name, {String status = 'Ongoing', int read = 0, int chapters = 3, bool installed = true}) async {
    if (installed) await db.sourcesDao.savePlugin(pluginId: plugin, name: plugin, version: '1', code: '');
    final id = await db.libraryDao.upsertNovel(NovelInput(pluginId: plugin, path: '/$name', name: name, status: status));
    await db.libraryDao.replaceChapters(id, [for (var i = 0; i < chapters; i++) ChapterInput(path: '/$name/$i', name: 'Chapter $i', position: i)]);
    await db.libraryDao.setInLibrary(id, true);
    if (read > 0) await db.libraryDao.setRead(id, [for (var i = 0; i < read; i++) '/$name/$i'], read: true);
    return id;
  }

  LibraryUpdater updater(NovelRefresher refresh, {int maxFailures = 3}) =>
      LibraryUpdater(db: db, refresh: refresh, log: AppLog(), maxConsecutiveFailures: maxFailures, now: () => clock);

  test('a novel whose source is not installed is not attempted, not a failure, and does not stop other novels', () async {
    await addNovel('gone', 'Orphan 1', read: 1, installed: false);
    await addNovel('gone', 'Orphan 2', read: 1, installed: false);
    await addNovel('gone', 'Orphan 3', read: 1, installed: false);
    await addNovel('gone', 'Orphan 4', read: 1, installed: false);
    await addNovel('here', 'Fine', read: 1);
    final asked = <String>[];
    final result = await updater((plugin, path) async {
      asked.add(path);
      return (id: 'x', newChapters: 1, newPaths: <String>[]);
    }).run(const UpdateSettings());
    expect(asked, ['/Fine'], reason: 'only the installed source is asked');
    expect(result!.notInstalled, 4);
    expect(result.failed, 0, reason: 'a missing source is not a failure of the source');
    expect(result.checked, 1);
    expect(result.newChapters, 1);
  });

  test('a source left out quietly (a server book folder away from home) is not asked, not a failure, not counted, and not for long', () async {
    await addNovel('folder:nas', 'On the NAS 1', read: 1);
    await addNovel('folder:nas', 'On the NAS 2', read: 1);
    await addNovel('here', 'Fine', read: 1);
    final asked = <String>[];
    var reachable = false;
    LibraryUpdater make() => LibraryUpdater(
          db: db,
          log: AppLog(),
          now: () => clock,
          skipSource: (id) async => id == 'folder:nas' && !reachable ? "can't be reached" : null,
          refresh: (plugin, path) async {
            asked.add(path);
            return (id: 'x', newChapters: 0, newPaths: <String>[]);
          },
        );
    final result = await make().run(const UpdateSettings());
    expect(asked, ['/Fine']);
    expect((result!.checked, result.failed, result.skipped), (1, 0, 2));
    reachable = true;
    clock = clock.add(const Duration(days: 1));
    asked.clear();
    final again = await make().run(const UpdateSettings());
    expect(asked, unorderedEquals(['/Fine', '/On the NAS 1', '/On the NAS 2']), reason: 'checked again at the next update');
    expect(again!.skipped, 0);
  });

  test('novels in a category that is left out of updates are not checked, by every rule that decides', () async {
    final a = await addNovel('p', 'Kept', read: 1);
    final b = await addNovel('p', 'Dropped one', read: 1);
    final both = await addNovel('p', 'Reading and dropped', read: 1);
    final reading = await db.categoriesDao.ensureCategory('Reading');
    final dropped = await db.categoriesDao.ensureCategory('Dropped');
    await db.categoriesDao.setExcludeFromUpdates(dropped, true);
    await db.categoriesDao.setNovelCategories(a, {reading});
    await db.categoriesDao.setNovelCategories(b, {dropped});
    await db.categoriesDao.setNovelCategories(both, {reading, dropped});
    final library = await db.libraryDao.watchLibrary().first;
    expect(LibraryUpdater.select(library, const UpdateSettings()).map((n) => n.name), ['Kept']);

    final asked = <String>[];
    final result = await updater((plugin, path) async {
      asked.add(path);
      return (id: 'x', newChapters: 0, newPaths: <String>[]);
    }).run(const UpdateSettings());
    expect(asked, ['/Kept'], reason: 'a running update leaves them out too');
    expect(result!.checked, 1);

    // The refresh on open follows the same rule.
    final row = library.firstWhere((l) => l.novel.name == 'Dropped one');
    bool due(bool excluded) => LibraryUpdater.dueOnOpen(
        novel: row.novel, started: true, excluded: excluded, fetchedAt: null, now: DateTime(2026, 11, 10), settings: const UpdateSettings(intervalHours: 6));
    expect(due(false), isTrue);
    expect(due(true), isFalse);
  });

  test('which novels are checked: finished and not-started ones can be skipped', () async {
    await addNovel('p', 'Ongoing read', read: 1);
    await addNovel('p', 'Done', status: 'Completed', read: 1);
    await addNovel('p', 'Not started');
    // Opened in the reader but nothing marked read yet: started, like the Continue button says.
    final opened = await addNovel('p', 'Opened only');
    await db.libraryDao.savePosition(opened, '/Opened only/0', const TextAnchor(offset: 10, length: 100, prefix: 'a', suffix: 'b'));
    final library = await db.libraryDao.watchLibrary().first;
    List<String> names(UpdateSettings s) => LibraryUpdater.select(library, s).map((n) => n.name).toList()..sort();
    expect(names(const UpdateSettings()), ['Ongoing read', 'Opened only'], reason: 'by default finished and not-started novels are skipped');
    expect(names(const UpdateSettings(skipNotStarted: false)), ['Not started', 'Ongoing read', 'Opened only']);
    expect(names(const UpdateSettings(skipCompleted: false, skipNotStarted: false)), ['Done', 'Not started', 'Ongoing read', 'Opened only']);
    expect(names(const UpdateSettings(skipCompleted: false)), ['Done', 'Ongoing read', 'Opened only'], reason: 'opened counts as started');
  });

  group('refresh on open', () {
    final now = DateTime(2026, 11, 10, 12);
    NovelRow row({String status = 'Ongoing', bool inLibrary = true}) => NovelRow(
        id: 'n', pluginId: 'p', path: '/n', name: 'N', status: status, genres: const [], inLibrary: inLibrary,
        createdAt: DateTime(2026), updatedAt: DateTime(2026));
    bool due({NovelRow? novel, bool started = true, DateTime? fetched, UpdateSettings settings = const UpdateSettings(intervalHours: 6)}) =>
        LibraryUpdater.dueOnOpen(novel: novel ?? row(), started: started, fetchedAt: fetched, now: now, settings: settings);

    test('follows the automatic-check interval: off never, otherwise when the list is older than it', () {
      expect(due(settings: const UpdateSettings(), fetched: null), isFalse, reason: 'automatic checks are off');
      expect(due(fetched: null), isTrue, reason: 'never fetched');
      expect(due(fetched: now.subtract(const Duration(hours: 7))), isTrue);
      expect(due(fetched: now.subtract(const Duration(hours: 5))), isFalse, reason: 'fetched within the 6 hour interval');
      expect(due(fetched: now.subtract(const Duration(hours: 2)), settings: const UpdateSettings(intervalHours: 1)), isTrue);
    });

    test('follows the skip rules, and only for library novels', () {
      final old = now.subtract(const Duration(days: 1));
      expect(due(fetched: old, novel: row(status: 'Completed')), isFalse, reason: 'skip completed (default)');
      expect(due(fetched: old, novel: row(status: 'Completed'), settings: const UpdateSettings(intervalHours: 6, skipCompleted: false)), isTrue);
      expect(due(fetched: old, started: false), isFalse, reason: 'skip not started (default)');
      expect(due(fetched: old, started: false, settings: const UpdateSettings(intervalHours: 6, skipNotStarted: false)), isTrue);
      expect(due(fetched: old, novel: row(inLibrary: false)), isFalse, reason: 'not a library novel');
    });
  });

  test('one chain of requests per source, sources side by side; counts new chapters', () async {
    for (final n in ['a1', 'a2', 'a3']) {
      await addNovel('A', n);
    }
    for (final n in ['b1', 'b2']) {
      await addNovel('B', n);
    }
    final active = <String, int>{};
    var maxPerSource = 0, maxTotal = 0;
    final order = <String>[];
    final u = updater((plugin, path) async {
      active[plugin] = (active[plugin] ?? 0) + 1;
      maxPerSource = [maxPerSource, active[plugin]!].reduce((a, b) => a > b ? a : b);
      maxTotal = [maxTotal, active.values.fold(0, (a, b) => a + b)].reduce((a, b) => a > b ? a : b);
      order.add('$plugin$path');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      active[plugin] = active[plugin]! - 1;
      return (id: 'x', newChapters: path == '/a2' ? 2 : (path == '/b1' ? 1 : 0), newPaths: const <String>[]);
    });
    final results = <LibraryUpdateResult>[];
    u.finished.listen(results.add);
    final r = (await u.run(const UpdateSettings(skipNotStarted: false)))!;
    await Future<void>.delayed(Duration.zero);

    expect(maxPerSource, 1, reason: 'never two requests to one source at once');
    expect(maxTotal, 2, reason: 'the two sources run side by side');
    expect(order.where((o) => o.startsWith('A')).toList(), ['A/a1', 'A/a2', 'A/a3'], reason: 'in order within a source');
    expect((r.checked, r.failed, r.newChapters, r.novelsWithNew, r.cancelled), (5, 0, 3, 2, false));
    expect(results, hasLength(1));
    expect(u.running, isFalse);
    expect(await u.lastRun(), clock, reason: 'last run recorded');
    u.dispose();
  });

  test('after repeated failures a source is skipped; others carry on; failures are counted', () async {
    for (final n in ['a1', 'a2', 'a3', 'a4', 'a5']) {
      await addNovel('A', n);
    }
    await addNovel('B', 'b1');
    final tried = <String>[];
    final u = updater(maxFailures: 2, (plugin, path) async {
      tried.add('$plugin$path');
      if (plugin == 'A') throw StateError('site down');
      return (id: 'x', newChapters: 1, newPaths: const <String>[]);
    });
    final r = (await u.run(everything))!;
    expect(tried.where((t) => t.startsWith('A')), hasLength(2), reason: 'stopped after 2 failures in a row');
    expect(tried, contains('B/b1'));
    expect((r.failed, r.newChapters), (2, 1));
    expect(u.total, 3, reason: 'skipped novels are not counted as pending');
    u.dispose();
  });

  test('cancel stops after the current novel; nothing else starts', () async {
    for (final n in ['a1', 'a2', 'a3']) {
      await addNovel('A', n);
    }
    late LibraryUpdater u;
    final tried = <String>[];
    u = updater((plugin, path) async {
      tried.add(path);
      u.cancel();
      return (id: 'x', newChapters: 0, newPaths: const <String>[]);
    });
    final r = (await u.run(everything))!;
    expect(tried, ['/a1']);
    expect(r.cancelled, isTrue);
    u.dispose();
  });

  test('a second run while one is running does nothing; the automatic check runs only when enabled and due', () async {
    await addNovel('A', 'a1');
    var calls = 0;
    final gate = Completer<void>();
    final u = updater((plugin, path) async {
      calls++;
      await gate.future;
      return (id: 'x', newChapters: 0, newPaths: const <String>[]);
    });
    final first = u.run(everything);
    await Future<void>.delayed(Duration.zero);
    expect(await u.run(everything), isNull);
    gate.complete();
    await first;
    expect(calls, 1);

    await u.runIfDue(const UpdateSettings(skipNotStarted: false));
    expect(calls, 1, reason: 'automatic checks are off');
    await u.runIfDue(const UpdateSettings(intervalHours: 6, skipNotStarted: false));
    expect(calls, 1, reason: 'the last check was a moment ago');
    clock = clock.add(const Duration(hours: 2));
    await u.runIfDue(const UpdateSettings(intervalHours: 6, skipNotStarted: false));
    expect(calls, 1, reason: 'every 6 hours: not due yet');
    await u.runIfDue(const UpdateSettings(intervalHours: 1, skipNotStarted: false));
    expect(calls, 2, reason: 'every hour: due after 2 hours');
    clock = clock.add(const Duration(hours: 7));
    await u.runIfDue(const UpdateSettings(intervalHours: 6, skipNotStarted: false));
    expect(calls, 3, reason: 'and every 6 hours is due 7 hours later');
    u.dispose();
  });

  test('a run that throws does not block later runs', () async {
    await db.customStatement('DROP TABLE installed_plugin'); // the first read of a run now throws
    final u = updater((plugin, path) async => (id: 'x', newChapters: 0, newPaths: const <String>[]));
    addTearDown(u.dispose);
    await expectLater(u.run(everything), throwsA(anything));
    await expectLater(u.run(everything), throwsA(anything), reason: 'tried again, not skipped as "already running"');
  });
}
