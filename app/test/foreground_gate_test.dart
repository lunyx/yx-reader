import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/app_log.dart';
import 'package:yx_reader/core/foreground_gate.dart';
import 'package:yx_reader/library/library_updater.dart';
import 'package:yx_reader/novel/download_queue.dart';
import 'package:yx_reader/settings/app_settings.dart';

void main() {
  const grace = Duration(milliseconds: 40);

  test('idle at first; busy while user work runs and for a moment after; nested work counts once', () async {
    final gate = ForegroundGate(grace: grace);
    await gate.whenIdle().timeout(const Duration(milliseconds: 100)); // immediate
    expect(gate.busy, isFalse);

    final release = Completer<void>();
    final a = gate.run(() => release.future);
    final b = gate.run(() async => 'b');
    await b;
    expect(gate.busy, isTrue, reason: 'a is still running');

    var idle = false;
    unawaited(gate.whenIdle().then((_) => idle = true));
    await Future<void>.delayed(grace * 2);
    expect(idle, isFalse);
    release.complete();
    await a;
    await Future<void>.delayed(grace ~/ 2);
    expect(idle, isFalse, reason: 'the grace period after the last one ends');
    await Future<void>.delayed(grace * 2);
    expect(idle, isTrue);
    expect(gate.busy, isFalse);
  });

  test('back-to-back user work (a chapter, then its preload) keeps background work waiting', () async {
    final gate = ForegroundGate(grace: grace);
    var idle = false;
    await gate.run(() async {});
    unawaited(gate.whenIdle().then((_) => idle = true));
    await Future<void>.delayed(grace ~/ 2);
    await gate.run(() async => Future<void>.delayed(grace)); // the next load starts within the grace
    expect(idle, isFalse);
    await Future<void>.delayed(grace * 3);
    expect(idle, isTrue);
  });

  test('a failing task still releases the gate', () async {
    final gate = ForegroundGate(grace: grace);
    await expectLater(gate.run<void>(() async => throw StateError('x')), throwsStateError);
    await gate.whenIdle().timeout(const Duration(milliseconds: 300));
  });

  test('library updates and downloads wait while the user is loading something', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final id = await db.libraryDao.upsertNovel(const NovelInput(pluginId: 'p', path: '/n', name: 'N'));
    await db.libraryDao.setInLibrary(id, true);
    final gate = ForegroundGate(grace: grace);

    var checked = 0, downloaded = 0;
    final updater = LibraryUpdater(db: db, log: AppLog(), gate: gate, refresh: (p, path) async {
      checked++;
      return (id: id, newChapters: 0);
    });
    final queue = DownloadQueue(log: AppLog(), gate: gate, download: (n, p) async {
      downloaded++;
      return true;
    });
    addTearDown(() {
      updater.dispose();
      queue.dispose();
    });
    final novel = (await db.libraryDao.novelById(id))!;

    final user = Completer<void>();
    unawaited(gate.run(() => user.future)); // the user opens a chapter
    final update = updater.run(const UpdateSettings());
    queue.enqueue(novel, ['/c1']);
    await Future<void>.delayed(grace * 3);
    expect((checked, downloaded), (0, 0), reason: 'both wait for the user');

    user.complete();
    await update;
    await Future<void>.delayed(grace * 3);
    expect((checked, downloaded), (1, 1), reason: 'and carry on afterwards');
  });
}
