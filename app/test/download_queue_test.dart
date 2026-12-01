import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/app_log.dart';
import 'package:yx_reader/core/keep_alive.dart';
import 'package:yx_reader/core/activity_notification.dart';
import 'package:yx_reader/novel/download_queue.dart';

NovelRow novel(String id) => NovelRow(
    id: id, pluginId: 'p', path: '/$id', name: 'Novel $id', status: 'Ongoing', genres: const [],
    inLibrary: false, createdAt: DateTime(2026), updatedAt: DateTime(2026));

void main() {
  test('downloads one at a time in order, skips duplicates, reports per novel', () async {
    final calls = <String>[];
    var active = 0, maxActive = 0;
    final q = DownloadQueue(
      log: AppLog(),
      download: (n, path) async {
        active++;
        maxActive = active > maxActive ? active : maxActive;
        calls.add('${n.id}$path');
        await Future<void>.delayed(const Duration(milliseconds: 5));
        active--;
        return true;
      },
    );
    addTearDown(q.dispose);
    final finished = <DownloadsFinished>[];
    q.events.listen(finished.add);

    expect(q.enqueue(novel('a'), ['/1', '/2', '/1']), 2);
    expect(q.enqueue(novel('a'), ['/2', '/3']), 1, reason: 'already queued chapters are skipped');
    q.enqueue(novel('b'), ['/1']);
    expect(q.progressOf('a')!.total, 3);
    expect(q.statusOf('a', '/3'), ChapterDownloadStatus.queued);
    expect(q.statusOf('a', '/1'), ChapterDownloadStatus.downloading, reason: 'starts right away');

    while (finished.length < 2) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(calls, ['a/1', 'a/2', 'a/3', 'b/1']);
    expect(maxActive, 1);
    expect(finished.map((f) => (f.novelId, f.done, f.failed)), [('a', 3, 0), ('b', 1, 0)]);
    expect(q.progressOf('a'), isNull);
    expect(q.statusOf('a', '/1'), ChapterDownloadStatus.none);
  });

  test('stops a novel after repeated failures and keeps going with others; cancel drops queued', () async {
    final gate = Completer<void>();
    final calls = <String>[];
    final q = DownloadQueue(
      log: AppLog(),
      maxConsecutiveFailures: 2,
      download: (n, path) async {
        calls.add('${n.id}$path');
        if (n.id == 'c') await gate.future;
        if (n.id == 'a') throw StateError('site down');
        return true;
      },
    );
    addTearDown(q.dispose);
    final finished = <DownloadsFinished>[];
    q.events.listen(finished.add);

    q.enqueue(novel('a'), ['/1', '/2', '/3', '/4']);
    q.enqueue(novel('b'), ['/1']);
    while (finished.length < 2) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    expect(calls, ['a/1', 'a/2', 'b/1']);
    expect(finished[0].novelId, 'a');
    expect(finished[0].failed, 2);
    expect(finished[0].stopReason, isA<StateError>());
    expect(finished[1].done, 1);

    q.enqueue(novel('c'), ['/1', '/2', '/3']);
    await Future<void>.delayed(Duration.zero);
    q.cancel('c');
    expect(q.statusOf('c', '/2'), ChapterDownloadStatus.none);
    expect(q.statusOf('c', '/1'), ChapterDownloadStatus.downloading, reason: 'the current one finishes');
    gate.complete();
    while (finished.length < 3) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    expect(finished[2].done, 1);
    expect(calls.where((c) => c.startsWith('c')), ['c/1']);
  });

  test('a chapter that never finishes times out instead of blocking the queue', () async {
    final q = DownloadQueue(
      log: AppLog(),
      chapterTimeout: const Duration(milliseconds: 50),
      download: (n, path) => path == '/1' ? Completer<bool>().future : Future.value(true),
    );
    addTearDown(q.dispose);
    final finished = <DownloadsFinished>[];
    q.events.listen(finished.add);
    q.enqueue(novel('a'), ['/1', '/2']);
    while (finished.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect((finished.single.done, finished.single.failed), (1, 1));
  });

  test('notification shows the novel being downloaded and opens it; its Cancel cancels everything', () async {
    final keepAlive = _FakeKeepAlive();
    final gate = Completer<void>();
    final q = DownloadQueue(log: AppLog(), download: (n, p) async {
      await gate.future;
      return true;
    });
    final notification = ActivityNotification(q, null, keepAlive, AppLog(), inForeground: () => true);
    addTearDown(() {
      notification.dispose();
      q.dispose();
    });

    q.enqueue(novel('a'), ['/1', '/2', '/3']);
    expect(keepAlive.shown.last, ('Downloading Novel a', '1 of 3'));
    expect(keepAlive.routes.last, '/novel?plugin=p&path=%2Fa');
    q.enqueue(novel('b'), ['/1']);
    expect(keepAlive.shown.last, ('Downloading Novel a', '1 of 3 · 1 more novel queued'));

    keepAlive.cancel.add(null);
    await Future<void>.delayed(Duration.zero);
    expect(q.progressOf('b'), isNull);
    expect(q.progressOf('a')!.total, 1, reason: 'only the chapter in progress remains');
    gate.complete();
    while (keepAlive.stops == 0) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    expect(q.allProgress, isEmpty);
    expect(keepAlive.finished, isEmpty, reason: 'cancelled work reports nothing');
  });

  test('each finished novel gets its own notification that opens it (the app in the background)', () async {
    final keepAlive = _FakeKeepAlive();
    final q = DownloadQueue(log: AppLog(), download: (n, p) async => p != '/bad' || (throw StateError('x')));
    final notification = ActivityNotification(q, null, keepAlive, AppLog(), inForeground: () => false);
    addTearDown(() {
      notification.dispose();
      q.dispose();
    });
    q.enqueue(novel('a'), ['/1', '/bad'], manual: true);
    q.enqueue(novel('b'), ['/1']);
    while (keepAlive.finished.length < 2) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    expect(keepAlive.finished.map((f) => (f.$2, f.$3, f.$4)), [
      ('Novel a', 'Downloaded 1 chapter, 1 failed', '/novel?plugin=p&path=%2Fa'),
      ('Novel b', 'Downloaded 1 chapter', '/novel?plugin=p&path=%2Fb'),
    ]);
    expect(keepAlive.finished[0].$1, isNot(keepAlive.finished[1].$1), reason: 'separate notifications');
  });

  test('with the app in front: what you asked for is shown on screen, not notified; what the app started is only notified', () async {
    final keepAlive = _FakeKeepAlive();
    final q = DownloadQueue(log: AppLog(), download: (n, p) async => true);
    final notification = ActivityNotification(q, null, keepAlive, AppLog(), inForeground: () => true);
    addTearDown(() {
      notification.dispose();
      q.dispose();
    });
    final events = <DownloadsFinished>[];
    q.events.listen(events.add);
    q.enqueue(novel('a'), ['/1'], manual: true);
    q.enqueue(novel('b'), ['/1']); // automatic download
    while (events.length < 2) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    expect({for (final e in events) e.novelId: e.manual}, {'a': true, 'b': false});
    expect(keepAlive.finished.map((f) => f.$2), ['Novel b'], reason: 'only the automatic one, even with the app open');
  });

  test('cancelling is reported as cancelled and is not notified', () async {
    final keepAlive = _FakeKeepAlive();
    final gate = Completer<void>();
    final q = DownloadQueue(log: AppLog(), download: (n, p) async {
      await gate.future;
      return true;
    });
    final notification = ActivityNotification(q, null, keepAlive, AppLog(), inForeground: () => false);
    addTearDown(() {
      notification.dispose();
      q.dispose();
    });
    final events = <DownloadsFinished>[];
    q.events.listen(events.add);
    q.enqueue(novel('a'), ['/1', '/2'], manual: true);
    q.cancel('a');
    gate.complete();
    while (events.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    expect(events.single.cancelled, isTrue);
    expect(keepAlive.finished, isEmpty);
  });

  test('a cancelled chapter that fails because the network dropped is not queued again', () async {
    var online = true;
    final onlineChanges = StreamController<bool>();
    final gate = Completer<void>();
    final calls = <String>[];
    final q = DownloadQueue(
      log: AppLog(),
      isOnline: () => online,
      onlineChanges: onlineChanges.stream,
      download: (n, p) async {
        calls.add(p);
        await gate.future;
        return true;
      },
    );
    addTearDown(() {
      q.dispose();
      onlineChanges.close();
    });
    final events = <DownloadsFinished>[];
    q.events.listen(events.add);
    q.enqueue(novel('a'), ['/1', '/2', '/3']);
    await Future<void>.delayed(Duration.zero);
    q.cancel('a');
    online = false;
    gate.completeError(Exception('connection lost'));
    while (events.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    expect(events.single.cancelled, isTrue);
    expect(q.statusOf('a', '/1'), ChapterDownloadStatus.none);
    online = true;
    onlineChanges.add(true);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(calls, ['/1'], reason: 'nothing is downloaded once the network is back');
  });
}

class _FakeKeepAlive implements BackgroundKeepAlive {
  final shown = <(String, String)>[];
  final routes = <String?>[];
  final finished = <(int, String, String, String?)>[];
  var stops = 0;
  final cancel = StreamController<void>.broadcast();
  @override
  Stream<void> get cancelRequests => cancel.stream;
  @override
  Stream<String> get openRequests => const Stream.empty();
  @override
  Future<String?> takePendingRoute() async => null;
  @override
  Future<void> notifyFinished({required int id, required String title, required String text, String? route}) async =>
      finished.add((id, title, text, route));
  @override
  Future<void> show({required String title, required String text, required int done, required int total, String? route}) async {
    shown.add((title, text));
    routes.add(route);
  }
  @override
  Future<void> stop() async => stops++;
}
