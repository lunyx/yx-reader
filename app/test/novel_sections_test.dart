import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/novel/novel_edit_screen.dart';
import 'package:yx_reader/settings/settings_screen.dart';
import 'package:yx_reader/novel/novel_screen.dart';
import 'package:yx_reader/novel/sections.dart';

void main() {
  editScreenTests();
  late AppServices services;
  late Directory dir;
  late String id;

  Future<void> settle(WidgetTester tester, [int rounds = 10]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> open(WidgetTester tester, {Map<String, Object?> settings = const {}, GroupMode? mode, int lastRead = -1}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_sections_test');
      services = await AppServices.create(
          db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      id = await services.db.libraryDao.upsertNovel(const NovelInput(pluginId: 'p', path: '/n', name: 'N'));
      // Chapter numbers repeat in every volume.
      await services.db.libraryDao.replaceChapters(id, [
        for (var v = 1; v <= 2; v++)
          for (var i = 1; i <= 3; i++)
            ChapterInput(path: '/v$v/$i', name: 'Chapter $i (v$v)', position: (v - 1) * 3 + i - 1, section: 'Volume $v'),
      ]);
      if (settings.isNotEmpty) await services.db.settingsDao.setSetting(chapterListSettingsKey, settings);
      if (mode != null) await services.db.settingsDao.setNovelSetting(id, groupModeKey, mode.name);
      if (lastRead >= 0) {
        await services.db.libraryDao.savePosition(id, '/v${lastRead ~/ 3 + 1}/${lastRead % 3 + 1}',
            const TextAnchor(offset: 1, length: 10, prefix: '', suffix: ''));
      }
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: const MaterialApp(home: NovelScreen(pluginId: 'p', path: '/n')),
    ));
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 5);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
    await tester.pump();
  }

  const on = {'groupOnlineBySection': true};

  testWidgets('off by default: one flat list, with the indicator showing it is not grouped', (tester) async {
    await open(tester);
    expect(find.byKey(const ValueKey('section-selector')), findsNothing);
    expect(find.text('6 chapters'), findsOneWidget);
    expect(find.text('Chapter 1 (v2)'), findsOneWidget);
    expect(find.byIcon(Icons.layers_outlined), findsOneWidget);
    await close(tester);
  });

  testWidgets('the global setting groups: one section at a time, picked from the selector', (tester) async {
    await open(tester, settings: on);
    expect(find.text('Volume 1 · 1 of 2'), findsOneWidget);
    expect(find.text('3 chapters'), findsOneWidget);
    expect(find.text('Chapter 1 (v1)'), findsOneWidget);
    expect(find.text('Chapter 1 (v2)'), findsNothing);
    expect(find.byIcon(Icons.layers), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('section-selector')));
    await settle(tester, 4);
    await tester.tap(find.text('Volume 2'));
    await settle(tester, 4);
    expect(find.text('Volume 2 · 2 of 2'), findsOneWidget);
    expect(find.text('Chapter 1 (v2)'), findsOneWidget);
    expect(find.text('Chapter 1 (v1)'), findsNothing);
    await close(tester);
  });

  testWidgets("a novel's own choice beats the default, both ways", (tester) async {
    await open(tester, settings: on, mode: GroupMode.off);
    expect(find.byKey(const ValueKey('section-selector')), findsNothing);
    expect(find.text('6 chapters'), findsOneWidget);
    await close(tester);
    await open(tester, mode: GroupMode.on);
    expect(find.text('Volume 1 · 1 of 2'), findsOneWidget);
    await close(tester);
  });

  testWidgets('opens at the section holding the continue chapter', (tester) async {
    await open(tester, settings: on, lastRead: 4); // Chapter 2 of Volume 2
    expect(find.text('Volume 2 · 2 of 2'), findsOneWidget);
    expect(find.text('Chapter 2 (v2)'), findsOneWidget);
    await close(tester);
  });

  testWidgets('jump to chapter stays in the section; with no match it offers the others', (tester) async {
    await open(tester, settings: on);
    await tester.tap(find.byTooltip('Jump to chapter'));
    await settle(tester, 3);
    await tester.enterText(find.byType(TextField), '2');
    await tester.tap(find.text('Go'));
    await settle(tester, 3);
    expect(find.text('Volume 1 · 1 of 2'), findsOneWidget, reason: 'chapter 2 exists here: no switch');

    await tester.tap(find.byTooltip('Jump to chapter'));
    await settle(tester, 3);
    await tester.enterText(find.byType(TextField), '(v2)');
    await tester.tap(find.text('Go'));
    await settle(tester, 3);
    expect(find.textContaining('Search the other sections too?'), findsOneWidget);
    await tester.tap(find.text('Search all'));
    await settle(tester, 4);
    expect(find.text('Volume 2 · 2 of 2'), findsOneWidget, reason: 'switched to where it was found');
    await tester.pump(const Duration(seconds: 3)); // the highlight fades
    await close(tester);
  });
}

void editScreenTests() {
  late AppServices services;
  late Directory dir;

  Future<void> settle(WidgetTester tester, [int rounds = 10]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<String> start(WidgetTester tester, {required int sections}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    late String id;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_edit_sections_test');
      services = await AppServices.create(
          db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      id = await services.db.libraryDao.upsertNovel(const NovelInput(pluginId: 'p', path: '/n', name: 'N'));
      await services.db.libraryDao.replaceChapters(id, [
        for (var i = 0; i < 4; i++) ChapterInput(path: '/c/$i', name: 'C$i', position: i, section: '${i % sections + 1}'),
      ]);
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: MaterialApp(home: NovelEditScreen(novelId: id)),
    ));
    await settle(tester);
    return id;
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

  testWidgets('edit novel: "Group by section" appears with two or more sections, and the choice is saved', (tester) async {
    final id = await start(tester, sections: 2);
    expect(find.byKey(const ValueKey('group-by-section')), findsOneWidget);
    expect(find.text('Follow default'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('group-by-section')));
    await tester.tap(find.byKey(const ValueKey('group-by-section')));
    await settle(tester, 4);
    await tester.tap(find.text('On').last);
    await settle(tester, 4);
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await settle(tester, 6);
    expect((await tester.runAsync(() => services.db.settingsDao.novelSettings(id)))![groupModeKey], 'on');
    await finish(tester);
  });

  testWidgets('Settings > Chapter list: the switch says it is for online sources and is saved', (tester) async {
    await start(tester, sections: 2);
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: const MaterialApp(home: SettingsScreen()),
    ));
    await settle(tester);
    final tile = find.text('Group chapters by section (online sources)');
    await tester.scrollUntilVisible(tile, 200, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('Book folder novels are always grouped'), findsOneWidget);
    await tester.tap(tile);
    await settle(tester, 4);
    expect(ChapterListSettings.fromJson(await tester.runAsync<Object?>(() => services.db.settingsDao.getSetting(chapterListSettingsKey))).groupOnlineBySection, isTrue);
    await finish(tester);
  });

  testWidgets('edit novel: no "Group by section" for a novel with one section', (tester) async {
    await start(tester, sections: 1);
    expect(find.byKey(const ValueKey('group-by-section')), findsNothing);
    await finish(tester);
  });
}
