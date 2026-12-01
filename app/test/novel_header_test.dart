import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/novel/novel_screen.dart';

void main() {
  late AppServices services;
  late Directory dir;

  Future<void> settle(WidgetTester tester, [int rounds = 10]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> tearDownServices(WidgetTester tester) async {
    // Let the database streams wind down on the fake clock before closing.
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 5);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
    await tester.pump();
  }

  testWidgets('jump to chapter puts it just below the pinned title bar', (tester) async {
    tester.view.padding = const FakeViewPadding(top: 24 * 3);
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1080, 2340);
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_jump_test');
      services = await AppServices.create(
          db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      final id = await services.db.libraryDao.upsertNovel(const NovelInput(pluginId: 'p', path: '/n', name: 'N'));
      await services.db.libraryDao.replaceChapters(id, [
        for (var i = 1; i <= 1000; i++) ChapterInput(path: '/c/$i', name: 'Chapter $i: Title', position: i - 1),
      ]);
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: const MaterialApp(home: NovelScreen(pluginId: 'p', path: '/n')),
    ));
    await settle(tester);

    await tester.tap(find.byTooltip('Jump to chapter'));
    await settle(tester, 3);
    await tester.enterText(find.byType(TextField), '600');
    await tester.tap(find.text('Go'));
    await settle(tester, 3);

    final bar = tester.getRect(find.byType(AppBar));
    final row = tester.getRect(find.text('Chapter 600: Title'));
    expect(row.top, greaterThanOrEqualTo(bar.bottom), reason: 'not hidden under the title bar');
    expect(row.top - bar.bottom, lessThan(2 * 60), reason: 'near the top, one row of context above');
    expect(find.text('Chapter 600: Title').hitTestable(), findsOneWidget);
    await tester.pump(const Duration(seconds: 3)); // the highlight fades
    await tearDownServices(tester);
  });

  testWidgets('"Continue" once chapters are marked read, even if none were opened', (tester) async {
    late String id;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_continue_test');
      services = await AppServices.create(
          db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      id = await services.db.libraryDao.upsertNovel(const NovelInput(pluginId: 'p', path: '/n', name: 'N'));
      await services.db.libraryDao.replaceChapters(id, [
        for (var i = 1; i <= 5; i++) ChapterInput(path: '/c/$i', name: 'Chapter $i', position: i - 1),
      ]);
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: const MaterialApp(home: NovelScreen(pluginId: 'p', path: '/n')),
    ));
    await settle(tester);
    expect(find.text('Start reading'), findsOneWidget);

    await tester.runAsync(() => services.db.libraryDao.setRead(id, ['/c/1', '/c/2'], read: true));
    await settle(tester);
    expect(find.text('Continue'), findsOneWidget);
    expect(await tester.runAsync(() => services.db.libraryDao.continueChapter(id)), '/c/3');
    await tearDownServices(tester);
  });

  testWidgets('a long description shows an arrow to expand it; a short one does not', (tester) async {
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_summary_test');
      services = await AppServices.create(
          db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      await services.db.libraryDao.upsertNovel(NovelInput(
          pluginId: 'p', path: '/long', name: 'Long', summary: List.filled(40, 'Ten million years ago, Li Qiye planted a bamboo.').join(' ')));
      await services.db.libraryDao.upsertNovel(const NovelInput(pluginId: 'p', path: '/short', name: 'Short', summary: 'A short blurb.'));
    });
    Future<void> open(String path) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [servicesProvider.overrideWithValue(services)],
        child: MaterialApp(home: NovelScreen(key: ValueKey(path), pluginId: 'p', path: path)),
      ));
      await settle(tester);
    }

    await open('/short');
    expect(find.byTooltip('Show more'), findsNothing);

    await open('/long');
    final collapsed = tester.getSize(find.textContaining('Ten million years ago').first).height;
    await tester.tap(find.byTooltip('Show more'));
    await tester.pump();
    expect(find.byTooltip('Show less'), findsOneWidget);
    expect(tester.getSize(find.textContaining('Ten million years ago').first).height, greaterThan(collapsed * 2));
    await tester.ensureVisible(find.byTooltip('Show less'));
    await tester.pump();
    await tester.tap(find.byTooltip('Show less'));
    await tester.pump();
    expect(find.byTooltip('Show more'), findsOneWidget);
    await tearDownServices(tester);
  });

  testWidgets('novel header: tidy author; status and source name', (tester) async {
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_header_test');
      services = await AppServices.create(
          db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      await services.db.sourcesDao.savePlugin(pluginId: 'anf.net', name: 'AllNovelFull', version: '1.0.0', code: '');
      // Stored before plugin output was tidied.
      await services.db.libraryDao.upsertNovel(const NovelInput(
          pluginId: 'anf.net', path: '/n', name: 'Emperor’s Domination', status: 'Completed',
          author: 'Yan Bi Xiao Sheng\n          ,\n        厌笔萧生'));
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: const MaterialApp(home: NovelScreen(pluginId: 'anf.net', path: '/n')),
    ));
    await settle(tester);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final names = find.text('Emperor’s Domination');
    expect(names, findsNWidgets(2), reason: 'top bar and header');
    for (final i in [0, 1]) {
      copied = null;
      await tester.longPress(names.at(i));
      await tester.pump();
      expect(copied, 'Emperor’s Domination');
      expect(find.text('Name copied'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('Yan Bi Xiao Sheng, 厌笔萧生'), findsOneWidget);
    expect(find.text('Completed · AllNovelFull'), findsOneWidget, reason: 'the source name, not the plugin id');

    await tearDownServices(tester);
  });
}
