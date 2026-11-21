import 'dart:io';

import 'package:material_ui/material_ui.dart';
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
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(WidgetTester tester, {required String pluginId, required String path, required List<String> chapterPaths}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_menu');
      services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      final id = await services.db.libraryDao.upsertNovel(NovelInput(pluginId: pluginId, path: path, name: 'N'));
      await services.db.libraryDao.replaceChapters(id, [
        for (var i = 0; i < chapterPaths.length; i++) ChapterInput(path: chapterPaths[i], name: 'Chapter ${i + 1}', position: i),
      ]);
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: MaterialApp(home: NovelScreen(pluginId: pluginId, path: path)),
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

  testWidgets('a local novel has View original (menu and chapter long-press) in place of Open in browser', (tester) async {
    await open(tester, pluginId: 'local', path: 'Book', chapterPaths: ['Book/Vol 1.epub|OEBPS/c.xhtml']);
    await tester.tap(find.byTooltip('More'));
    await settle(tester, 3);
    expect(find.text('View original'), findsOneWidget);
    expect(find.text('Open in browser'), findsNothing);
    await tester.tapAt(const Offset(10, 10)); // close the menu
    await settle(tester, 3);

    await tester.longPress(find.text('Chapter 1'));
    await settle(tester, 4);
    expect(find.text('View original'), findsOneWidget);
    await close(tester);
  });

  testWidgets('an online novel keeps Open in browser and has no View original', (tester) async {
    await open(tester, pluginId: 'p', path: '/n', chapterPaths: ['/c/1']);
    await tester.tap(find.byTooltip('More'));
    await settle(tester, 3);
    expect(find.text('Open in browser'), findsOneWidget);
    expect(find.text('View original'), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await settle(tester, 3);
    await tester.longPress(find.text('Chapter 1'));
    await settle(tester, 4);
    expect(find.text('View original'), findsNothing);
    await close(tester);
  });
}
