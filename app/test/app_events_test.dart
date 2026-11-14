// Who started it decides how a result is shown: what you asked for is a
// snackbar; what the app started itself is only a notification.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/app.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/settings/app_settings.dart';

void main() {
  late AppServices services;
  late Directory dir;
  late String novelId;

  Future<void> settle(WidgetTester tester, [int rounds = 6]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> start(WidgetTester tester) async {
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_events');
      services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      novelId = await services.db.libraryDao.upsertNovel(const NovelInput(pluginId: 'p', path: '/a', name: 'Novel A'));
    });
    await tester.pumpWidget(ProviderScope(overrides: [servicesProvider.overrideWithValue(services)], child: const YxReaderApp()));
    await settle(tester);
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 4);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
    await tester.pump();
  }

  testWidgets('Update library, started by you, says how it went; the automatic check says nothing on screen', (tester) async {
    await start(tester);
    await tester.runAsync(() => services.updater.run(const UpdateSettings(), manual: false));
    await settle(tester);
    expect(find.byType(SnackBar), findsNothing, reason: 'the app started it: a notification only');

    await tester.runAsync(() => services.updater.run(const UpdateSettings(), manual: true));
    await settle(tester);
    expect(find.byType(SnackBar), findsOneWidget);
    await finish(tester);
  });

  testWidgets('a download you asked for says how it ended; an automatic one does not', (tester) async {
    await start(tester);
    final novel = (await tester.runAsync(() => services.db.libraryDao.novelById(novelId)))!;

    // The source isn't installed, so the chapter fails: an ending worth saying.
    services.downloads.enqueue(novel, ['/automatic']);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await settle(tester);
    expect(find.byType(SnackBar), findsNothing, reason: 'the app started it: a notification only');

    services.downloads.enqueue(novel, ['/asked'], manual: true);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await settle(tester);
    expect(find.textContaining('Novel A: downloaded 0 chapters, 1 failed'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('cancelling downloads says so', (tester) async {
    await start(tester);
    final novel = (await tester.runAsync(() => services.db.libraryDao.novelById(novelId)))!;
    services.downloads.enqueue(novel, ['/1', '/2', '/3'], manual: true);
    services.downloads.cancel(novel.id);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await settle(tester);
    expect(find.textContaining('Novel A: downloads cancelled'), findsOneWidget);
    await finish(tester);
  });
}
