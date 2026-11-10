import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/app_log.dart';
import 'package:yx_reader/library/library_updater.dart';
import 'package:yx_reader/settings/app_settings.dart';

void main() {
  late AppDatabase db;
  var clock = DateTime(2026, 11, 10, 12);

  setUp(() async {
    db = AppDatabase.memory();
    clock = DateTime(2026, 11, 10, 12);
  });
  tearDown(() => db.close());

  Future<String> addNovel(String plugin, String name, {String status = 'Ongoing', int read = 0, int chapters = 3}) async {
    final id = await db.libraryDao.upsertNovel(NovelInput(pluginId: plugin, path: '/$name', name: name, status: status));
    await db.libraryDao.replaceChapters(id, [for (var i = 0; i < chapters; i++) ChapterInput(path: '/$name/$i', name: 'Chapter $i', position: i)]);
    await db.libraryDao.setInLibrary(id, true);
    if (read > 0) await db.libraryDao.setRead(id, [for (var i = 0; i < read; i++) '/$name/$i'], read: true);
    return id;
  }

  LibraryUpdater updater(NovelRefresher refresh, {int maxFailures = 3}) =>
      LibraryUpdater(db: db, refresh: refresh, log: AppLog(), maxConsecutiveFailures: maxFailures, now: () => clock);

  test('which novels are checked: finished and not-started ones can be skipped', () async {
    await addNovel('p', 'Ongoing read', read: 1);
    await addNovel('p', 'Done', status: 'Completed', read: 1);
    await addNovel('p', 'Not started');
    // Opened in the reader but nothing marked read yet: started, like the Continue button says.
    final opened = await addNovel('p', 'Opened only');
    await db.libraryDao.savePosition(opened, '/Opened only/0', const TextAnchor(offset: 10, length: 100, prefix: 'a', suffix: 'b'));
    final library = await db.libraryDao.watchLibrary().first;
    List<String> names(UpdateSettings s) => LibraryUpdater.select(library, s).map((n) => n.name).toList()..sort();
    expect(names(const UpdateSettings()), ['Not started', 'Ongoing read', 'Opened only'], reason: 'defaults skip completed');
    expect(names(const UpdateSettings(skipCompleted: false)), ['Done', 'Not started', 'Ongoing read', 'Opened only']);
    expect(names(const UpdateSettings(skipNotStarted: true)), ['Ongoing read', 'Opened only'], reason: 'opened counts as started');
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

  test('new chapters go to the download hook only when enabled, and only for novels you have started', () async {
    await addNovel('A', 'read', read: 1);
    await addNovel('A', 'fresh'); // not started
    final handed = <String, List<String>>{};
    Future<void> run(UpdateSettings settings) async {
      handed.clear();
      final u = LibraryUpdater(
        db: db,
        log: AppLog(),
        now: () => clock,
        onNewChapters: (novel, paths) async => handed[novel.name] = paths,
        refresh: (plugin, path) async => (id: 'x', newChapters: 2, newPaths: ['$path/new1', '$path/new2']),
      );
      await u.run(settings);
      u.dispose();
    }

    await run(const UpdateSettings());
    expect(handed, isEmpty, reason: 'off by default');
    await run(const UpdateSettings(autoDownload: true));
    expect(handed, {'read': ['/read/new1', '/read/new2']}, reason: "only the started novel; 'fresh' is not started");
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
    final r = (await u.run(const UpdateSettings()))!;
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
    final r = (await u.run(const UpdateSettings()))!;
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
    final first = u.run(const UpdateSettings());
    await Future<void>.delayed(Duration.zero);
    expect(await u.run(const UpdateSettings()), isNull);
    gate.complete();
    await first;
    expect(calls, 1);

    await u.runIfDue(const UpdateSettings());
    expect(calls, 1, reason: 'automatic checks are off');
    await u.runIfDue(const UpdateSettings(intervalHours: 6));
    expect(calls, 1, reason: 'the last check was a moment ago');
    clock = clock.add(const Duration(hours: 2));
    await u.runIfDue(const UpdateSettings(intervalHours: 6));
    expect(calls, 1, reason: 'every 6 hours: not due yet');
    await u.runIfDue(const UpdateSettings(intervalHours: 1));
    expect(calls, 2, reason: 'every hour: due after 2 hours');
    clock = clock.add(const Duration(hours: 7));
    await u.runIfDue(const UpdateSettings(intervalHours: 6));
    expect(calls, 3, reason: 'and every 6 hours is due 7 hours later');
    u.dispose();
  });
}
