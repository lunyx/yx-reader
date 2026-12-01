// Back never skips a screen or quits early: Log > Settings > Library > quit;
// reader after "next chapter" > novel.
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/app.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/novel/novel_screen.dart';
import 'package:yx_reader/reader/reader_screen.dart';
import 'package:yx_reader/router.dart';
import 'package:yx_reader/settings/log_screen.dart';
import 'package:yx_reader/settings/settings_screen.dart';

void main() {
  late AppServices services;
  late Directory dir;
  late String novelId;
  late GoRouterFinder router;
  var quits = 0, toBack = 0;

  Future<void> settle(WidgetTester tester, [int rounds = 8]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> start(WidgetTester tester) async {
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_back_test');
      services = await AppServices.create(
          db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      novelId = await services.db.libraryDao.upsertNovel(const NovelInput(pluginId: 'p', path: '/n', name: 'Novel'));
      await services.db.libraryDao.replaceChapters(novelId, [
        for (var i = 0; i < 3; i++) ChapterInput(path: '/c/$i', name: 'Chapter ${i + 1}', position: i),
      ]);
      for (var i = 0; i < 3; i++) {
        await services.novels.saveChapter(novelId, '/c/$i', '<p>Chapter ${i + 1} text.</p>', DownloadOrigin.manual);
      }
    });
    quits = 0;
    toBack = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.pop') quits++;
      return null;
    });
    const system = MethodChannel('yx_reader/system');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(system, (call) async {
      if (call.method == 'moveToBack') toBack++;
      return true;
    });
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(system, null);
    });
    late ProviderContainer container;
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: Consumer(builder: (context, ref, _) {
        container = ProviderScope.containerOf(context);
        return const YxReaderApp();
      }),
    ));
    await settle(tester);
    router = GoRouterFinder(container);
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settle(tester, 5);
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 5);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
    await tester.pump();
  }

  testWidgets('Log > Settings > Library > background (Android: the session survives)', (tester) async {
    await start(tester);
    router.of.go('/settings');
    await settle(tester);
    await tester.scrollUntilVisible(find.text('View log'), 200); // Debugging is the last section
    await tester.tap(find.text('View log'));
    await settle(tester);
    expect(find.byType(LogScreen), findsOneWidget);

    await back(tester);
    expect(find.byType(LogScreen), findsNothing);
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(quits, 0);

    await back(tester);
    expect(find.widgetWithText(AppBar, 'Library'), findsOneWidget, reason: 'other tabs go back to Library first');
    expect(quits, 0);

    await back(tester);
    expect(toBack, 1, reason: 'Back from Library sends the app to the background');
    expect(quits, 0, reason: 'not finished: the session and its log survive');
    expect(find.widgetWithText(AppBar, 'Library'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('reader: after jumping to another chapter, Back returns to the novel', (tester) async {
    await start(tester);
    router.of.push(novelLocation('p', '/n'));
    await settle(tester);
    router.of.push(readerLocation(novelId, '/c/0'));
    await settle(tester, 12);
    await tester.tapAt(tester.getCenter(find.byType(ReaderScreen))); // show controls
    await settle(tester, 3);
    await tester.tap(find.byTooltip('Chapters'));
    await settle(tester, 8);
    await tester.tap(find.widgetWithText(ListTile, 'Chapter 2'));
    await settle(tester, 12);
    expect(find.byType(ReaderScreen), findsOneWidget);

    await back(tester);
    expect(find.byType(ReaderScreen), findsNothing);
    expect(find.byType(NovelScreen), findsOneWidget);
    expect(quits, 0);
    await finish(tester);
  });
}

/// Reads the app's router from the provider container.
class GoRouterFinder {
  GoRouterFinder(this._container);
  final ProviderContainer _container;
  GoRouter get of => _container.read(routerProvider);
}
