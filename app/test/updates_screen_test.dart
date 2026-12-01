import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/activity_notification.dart';
import 'package:yx_reader/core/app_log.dart';
import 'package:yx_reader/core/keep_alive.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/library/library_updater.dart';
import 'package:yx_reader/library/updates_screen.dart';
import 'package:yx_reader/settings/app_settings.dart';
import 'package:yx_reader/novel/download_queue.dart';

NovelRow novel(String id, String name) => NovelRow(
    id: id, pluginId: 'p', path: '/$id', name: name, status: 'Ongoing', genres: const [], inLibrary: true,
    createdAt: DateTime(2026), updatedAt: DateTime(2026));

UpdateEntry entry(NovelRow n, int chapter, DateTime foundAt, {bool read = false}) =>
    UpdateEntry(novel: n, chapterPath: '/${n.id}/$chapter', chapterName: 'Chapter $chapter', foundAt: foundAt, read: read);

class _FakeKeepAlive extends NoKeepAlive {
  final shown = <(String, String, String?)>[];
  final finished = <(String, String, String?)>[];
  var stops = 0;
  @override
  Future<void> show({required String title, required String text, required int done, required int total, String? route}) async =>
      shown.add((title, text, route));
  @override
  Future<void> notifyFinished({required int id, required String title, required String text, String? route}) async =>
      finished.add((title, text, route));
  @override
  Future<void> stop() async => stops++;
}

void main() {
  test('updates are grouped by local day, then by novel, in order', () {
    final now = DateTime(2026, 11, 10, 15);
    final a = novel('a', 'A'), b = novel('b', 'B');
    final days = groupUpdates([
      entry(b, 1, DateTime(2026, 11, 10, 14)),
      entry(a, 5, DateTime(2026, 11, 10, 9)),
      entry(a, 6, DateTime(2026, 11, 10, 9)),
      entry(a, 4, DateTime(2026, 11, 9, 20)),
      entry(a, 1, DateTime(2026, 11, 1, 8)),
      entry(a, 0, DateTime(2025, 12, 25, 8)),
    ], now);
    expect(days.map((d) => d.label), ['Today', 'Yesterday', 'Sun, Nov 1', 'Thu, Dec 25, 2025']);
    expect(days[0].groups.map((g) => (g.novel.name, g.entries.length)), [('B', 1), ('A', 2)]);
    expect(days[1].groups.single.entries.single.chapterName, 'Chapter 4');
  });

  test('a row opens the first unread new chapter', () {
    final a = novel('a', 'A');
    final g = NovelUpdates(a, [entry(a, 1, DateTime(2026), read: true), entry(a, 2, DateTime(2026)), entry(a, 3, DateTime(2026))]);
    expect(g.target.chapterPath, '/a/2');
    expect(NovelUpdates(a, [entry(a, 1, DateTime(2026), read: true)]).target.chapterPath, '/a/1', reason: 'all read: the first');
  });

  testWidgets('the Updates tab lists new chapters by day and novel; empty state explains', (tester) async {
    late AppServices services;
    late Directory dir;
    late String id;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_updates_screen');
      services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      id = await services.db.libraryDao.upsertNovel(const NovelInput(pluginId: 'p', path: '/n', name: 'Emperor’s Domination'));
      await services.db.libraryDao.replaceChapters(id, [for (var i = 1; i <= 5; i++) ChapterInput(path: '/c$i', name: 'Chapter 720$i', position: i - 1)]);
    });
    Future<void> settle([int rounds = 8]) async {
      for (var i = 0; i < rounds; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    tester.view.physicalSize = const Size(1080, 2000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: const MaterialApp(home: UpdatesScreen()),
    ));
    await settle();
    expect(find.textContaining('No new chapters yet'), findsOneWidget);

    await tester.runAsync(() => services.db.updatesDao.record(id, ['/c4', '/c5']));
    await settle();
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Emperor’s Domination'), findsOneWidget);
    expect(find.textContaining('2 new chapters · Chapter 7204 – Chapter 7205'), findsOneWidget);

    await tester.tap(find.byTooltip('Update library'));
    await settle();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
    await settle(5);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
    await tester.pump();
  });

  test('the notification shows library updates (and cancel stops them); the automatic check is notified even with the app open; one you started only when the app is in the background', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await db.sourcesDao.savePlugin(pluginId: 'p', name: 'P', version: '1', code: '');
    final id = await db.libraryDao.upsertNovel(const NovelInput(pluginId: 'p', path: '/n', name: 'N'));
    await db.libraryDao.setInLibrary(id, true);
    final keepAlive = _FakeKeepAlive();
    final updater = LibraryUpdater(
        db: db, log: AppLog(), refresh: (plugin, path) async => (id: id, newChapters: 3, newPaths: const <String>['/a', '/b', '/c']));
    final queue = DownloadQueue(log: AppLog(), download: (n, p) async => true);
    var foreground = true;
    final notification = ActivityNotification(queue, updater, keepAlive, AppLog(), inForeground: () => foreground);
    addTearDown(() {
      notification.dispose();
      updater.dispose();
      queue.dispose();
    });

    await updater.run(const UpdateSettings(skipNotStarted: false)); // the automatic check, app open
    await Future<void>.delayed(Duration.zero);
    expect(keepAlive.shown.first, ('Updating library', '1 of 1', '/updates'));
    expect(keepAlive.finished.single, ('Library updated', '3 new chapters in 1 novel', '/updates'));

    keepAlive.finished.clear();
    await updater.run(const UpdateSettings(skipNotStarted: false), manual: true);
    await Future<void>.delayed(Duration.zero);
    expect(keepAlive.finished, isEmpty, reason: 'you started it and the app is open: shown on screen');

    foreground = false;
    await updater.run(const UpdateSettings(skipNotStarted: false), manual: true);
    await Future<void>.delayed(Duration.zero);
    expect(keepAlive.finished, hasLength(1), reason: 'you started it, then left the app');
  });
}
