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
    final library = await db.libraryDao.watchLibrary().first;
    List<String> names(UpdateSettings s) => LibraryUpdater.select(library, s).map((n) => n.name).toList()..sort();
    expect(names(const UpdateSettings()), ['Not started', 'Ongoing read'], reason: 'defaults skip completed');
    expect(names(const UpdateSettings(skipCompleted: false)), ['Done', 'Not started', 'Ongoing read']);
    expect(names(const UpdateSettings(skipNotStarted: true)), ['Ongoing read']);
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
      return (id: 'x', newChapters: path == '/a2' ? 2 : (path == '/b1' ? 1 : 0));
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

  test('few sources are checked side by side, so connections and CPU stay free for the user', () async {
    for (var i = 0; i < 6; i++) {
      await addNovel('S$i', 'n$i');
    }
    var active = 0, peak = 0;
    final u = LibraryUpdater(db: db, log: AppLog(), maxParallelSources: 3, now: () => clock, refresh: (plugin, path) async {
      active++;
      peak = active > peak ? active : peak;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      active--;
      return (id: 'x', newChapters: 0);
    });
    final r = (await u.run(const UpdateSettings()))!;
    expect((r.checked, peak), (6, 3));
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
      return (id: 'x', newChapters: 1);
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
      return (id: 'x', newChapters: 0);
    });
    final r = (await u.run(const UpdateSettings()))!;
    expect(tried, ['/a1']);
    expect(r.cancelled, isTrue);
    u.dispose();
  });

  test('a second run while one is running does nothing; launch updates wait an hour between runs and need the setting', () async {
    await addNovel('A', 'a1');
    var calls = 0;
    final gate = Completer<void>();
    final u = updater((plugin, path) async {
      calls++;
      await gate.future;
      return (id: 'x', newChapters: 0);
    });
    final first = u.run(const UpdateSettings());
    await Future<void>.delayed(Duration.zero);
    expect(await u.run(const UpdateSettings()), isNull);
    gate.complete();
    await first;
    expect(calls, 1);

    await u.runOnLaunch(const UpdateSettings(onLaunch: false));
    expect(calls, 1, reason: 'the setting is off');
    await u.runOnLaunch(const UpdateSettings(onLaunch: true));
    expect(calls, 1, reason: 'ran a moment ago');
    clock = clock.add(const Duration(hours: 2));
    await u.runOnLaunch(const UpdateSettings(onLaunch: true, launchGapMinutes: 6 * 60));
    expect(calls, 1, reason: 'the gap is configurable: 6 hours is not over yet');
    await u.runOnLaunch(const UpdateSettings(onLaunch: true));
    expect(calls, 2, reason: 'the default gap is an hour');
    u.dispose();
  });
}
