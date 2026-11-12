
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_host/plugin_host.dart' show BridgeRequest;
import 'package:plugin_services/plugin_services.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/app_log.dart';
import 'package:yx_reader/core/network_status.dart';
import 'package:yx_reader/core/widgets.dart' show describeError;
import 'package:yx_reader/library/library_updater.dart';
import 'package:yx_reader/novel/download_queue.dart';
import 'package:yx_reader/settings/app_settings.dart';

NovelRow novel(String id) => NovelRow(
    id: id, pluginId: 'p', path: '/$id', name: 'Novel $id', status: 'Ongoing', genres: const [],
    inLibrary: true, createdAt: DateTime(2026), updatedAt: DateTime(2026));

Future<void> until(bool Function() done) async {
  for (var i = 0; i < 400 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  test('manual network status: reports changes only when the state changes', () async {
    final n = ManualNetworkStatus();
    addTearDown(n.dispose);
    final seen = <bool>[];
    n.changes.listen(seen.add);
    n.online = true;
    n.online = false;
    n.online = false;
    n.online = true;
    await Future<void>.delayed(Duration.zero);
    expect(seen, [false, true]);
  });

  test('requests fail at once while offline, with a message that says so', () async {
    var online = false;
    final c = PluginHttpClient(cookies: MemoryCookieStore(), userAgent: () => 'x', isOnline: () => online);
    addTearDown(c.close);
    final watch = Stopwatch()..start();
    await expectLater(
      c.send(BridgeRequest(url: 'http://nonexistent.invalid/', method: 'GET', headers: const {})),
      throwsA(isA<NetworkFailure>().having((e) => e.message, 'message', offlineMessage)),
    );
    expect(watch.elapsed, lessThan(const Duration(milliseconds: 500)), reason: 'no DNS lookup, no retries');
    expect(describeError(NetworkFailure(offlineMessage)), offlineMessage);
  });

  group('downloads', () {
    test('paused while offline: nothing is tried, nothing fails; resumes when the network is back', () async {
      final net = ManualNetworkStatus(online: false);
      addTearDown(net.dispose);
      final calls = <String>[];
      final q = DownloadQueue(
        log: AppLog(),
        isOnline: () => net.online,
        onlineChanges: net.changes,
        download: (n, path) async {
          calls.add('${n.id}$path');
          return true;
        },
      );
      addTearDown(q.dispose);
      final finished = <DownloadsFinished>[];
      q.events.listen(finished.add);

      q.enqueue(novel('a'), ['/1', '/2', '/3']);
      await until(() => q.waitingForNetwork);
      expect(q.waitingForNetwork, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(calls, isEmpty, reason: 'airplane mode: no attempts');
      expect(q.progressOf('a')!.failed, 0);

      net.online = true;
      await until(() => finished.isNotEmpty);
      expect(calls, ['a/1', 'a/2', 'a/3']);
      expect((finished.single.done, finished.single.failed, finished.single.stopReason), (3, 0, null));
      expect(q.waitingForNetwork, isFalse);
    });

    test('the network going away mid-chapter is not a failure: the chapter goes back and is retried later', () async {
      final net = ManualNetworkStatus();
      addTearDown(net.dispose);
      var first = true;
      final calls = <String>[];
      final q = DownloadQueue(
        log: AppLog(),
        isOnline: () => net.online,
        onlineChanges: net.changes,
        download: (n, path) async {
          calls.add(path);
          if (first) {
            first = false;
            net.online = false; // airplane mode switched on during this download
            throw NetworkFailure(offlineMessage);
          }
          return true;
        },
      );
      addTearDown(q.dispose);
      final finished = <DownloadsFinished>[];
      q.events.listen(finished.add);
      q.enqueue(novel('a'), ['/1', '/2']);
      await until(() => q.waitingForNetwork);
      expect(q.progressOf('a')!.failed, 0, reason: 'not counted as a failure');
      expect(q.statusOf('a', '/1'), ChapterDownloadStatus.queued);

      net.online = true;
      await until(() => finished.isNotEmpty);
      expect(calls, ['/1', '/1', '/2'], reason: 'the interrupted chapter first');
      expect((finished.single.done, finished.single.failed), (2, 0));
    });

    test('cancelling while paused ends the wait', () async {
      final net = ManualNetworkStatus(online: false);
      addTearDown(net.dispose);
      final q = DownloadQueue(log: AppLog(), isOnline: () => net.online, onlineChanges: net.changes, download: (n, p) async => true);
      addTearDown(q.dispose);
      q.enqueue(novel('a'), ['/1']);
      await until(() => q.waitingForNetwork);
      q.cancel('a');
      await until(() => !q.waitingForNetwork);
      expect(q.waitingForNetwork, isFalse);
      expect(q.progressOf('a'), isNull);
    });
  });

  group('library updates', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase.memory());
    tearDown(() => db.close());

    Future<void> addNovel(String name) async {
      await db.sourcesDao.savePlugin(pluginId: 'p', name: 'P', version: '1', code: '');
      final id = await db.libraryDao.upsertNovel(NovelInput(pluginId: 'p', path: '/$name', name: name));
      await db.libraryDao.setInLibrary(id, true);
      await db.libraryDao.setRead(id, ['/x'], read: true);
    }

    const settings = UpdateSettings(intervalHours: 1, skipNotStarted: false);

    test('offline: local novels are still checked (they need no network), online ones are not, and the check does not count as done', () async {
      await addNovel('Online');
      await db.sourcesDao.savePlugin(pluginId: 'local', name: 'Local', version: '1', code: '');
      final local = await db.libraryDao.upsertNovel(const NovelInput(pluginId: 'local', path: 'Book', name: 'Book'));
      await db.libraryDao.setInLibrary(local, true);
      await db.libraryDao.setRead(local, ['/x'], read: true);
      final asked = <String>[];
      final u = LibraryUpdater(
        db: db,
        log: AppLog(),
        isOnline: () => false,
        refresh: (p, path) async {
          asked.add('$p$path');
          return (id: 'x', newChapters: 0, newPaths: <String>[]);
        },
      );
      addTearDown(u.dispose);
      final r = await u.run(settings);
      expect(asked, ['localBook'], reason: 'only the local novel');
      expect(r!.offline, isFalse);
      expect(await u.lastRun(), isNull, reason: 'the online novels are still due');
      asked.clear();
      await u.runIfDue(settings);
      expect(asked, ['localBook'], reason: 'the automatic check runs too, for the local ones');
    });

    test('offline: nothing is tried, the result says so, and the check does not count as done', () async {
      await addNovel('A');
      var online = false;
      var asked = 0;
      final u = LibraryUpdater(
        db: db,
        log: AppLog(),
        isOnline: () => online,
        refresh: (p, path) async {
          asked++;
          return (id: 'x', newChapters: 0, newPaths: <String>[]);
        },
      );
      addTearDown(u.dispose);
      final results = <LibraryUpdateResult>[];
      u.finished.listen(results.add);
      final r = await u.run(settings);
      await Future<void>.delayed(Duration.zero);
      expect(r!.offline, isTrue);
      expect(results.single.offline, isTrue, reason: 'a manual update tells the user');
      expect(asked, 0);
      expect(await u.lastRun(), isNull);

      results.clear();
      await u.runIfDue(settings);
      await Future<void>.delayed(Duration.zero);
      expect(results, isEmpty, reason: 'the automatic check stays silent');
      expect(await u.lastRun(), isNull);

      online = true;
      await u.runIfDue(settings);
      expect(asked, 1, reason: 'due, so it runs once the network is back');
      expect(await u.lastRun(), isNotNull);
    });

    test('a check where every attempt failed is not recorded, so the next one stays due; a partial one is', () async {
      await addNovel('A');
      await addNovel('B');
      var failAll = true;
      final u = LibraryUpdater(
        db: db,
        log: AppLog(),
        refresh: (p, path) async {
          if (failAll || path == '/A') throw NetworkFailure('Failed host lookup');
          return (id: 'x', newChapters: 0, newPaths: <String>[]);
        },
      );
      addTearDown(u.dispose);
      await u.run(settings);
      expect(await u.lastRun(), isNull, reason: 'everything failed: not a check');
      failAll = false;
      await u.run(settings);
      expect(await u.lastRun(), isNotNull, reason: 'one worked');
    });
  });
}
