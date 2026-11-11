// The chapter-list refresh through the novel screen, with a local test plugin
// shaped like Wuxia World (named groups, side stories first, locked chapters).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/novel/novel_categories_line.dart';
import 'package:yx_reader/novel/novel_screen.dart';

// Chapter 2 is locked until the second fetch (unlocked on the site meanwhile).
const _plugin = r'''
let fetches = 0;
exports.default = {
  id: 'ww', name: 'WW', site: 'https://ww.example/', version: '1.0.0',
  popularNovels: async () => [], searchNovels: async () => [],
  parseNovel: async (path) => {
    fetches++;
    return { path, name: 'ED', chapters: [
      { name: 'Side Story 1', path: '/s1', page: 'Side Stories' },
      { name: 'Chapter 1', path: '/c1', page: 'Chapters 1-99' },
      { name: 'Chapter 2' + (fetches === 1 ? ' 🔒' : ''), path: '/c2', page: 'Chapters 1-99' },
    ] };
  },
  parseChapter: async (path) => '<p>full text of ' + path + ' (fetch ' + fetches + ')</p>',
};''';

void main() {
  testWidgets('refresh button: re-fetches the list (side stories last) and clears copies of newly unlocked chapters',
      (tester) async {
    late AppServices services;
    late Directory dir;
    late String id;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_refresh_test');
      services = await AppServices.create(
          db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      await services.db.sourcesDao.savePlugin(pluginId: 'ww', name: 'WW', version: '1.0.0', code: _plugin);
      id = await services.novels.openNovel('ww', '/ed'); // first fetch: chapter 2 locked
      // A preview of the locked chapter saved before this change existed.
      await services.novels.saveChapter(id, '/c2', '<p>preview…</p>', DownloadOrigin.read);
      // In the library, in two categories: they show in the header.
      await services.db.libraryDao.setInLibrary(id, true);
      await services.db.categoriesDao.setNovelCategories(
          id, {await services.db.categoriesDao.ensureCategory('Reading'), await services.db.categoriesDao.ensureCategory('Cultivation')});
    });
    Future<void> settle([int rounds = 8]) async {
      for (var i = 0; i < rounds; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: const MaterialApp(home: NovelScreen(pluginId: 'ww', path: '/ed')),
    ));
    await settle();
    List<String> names() => [for (final t in tester.widgetList<ListTile>(find.byType(ListTile))) if (t.title case Text(:final data?)) data]
        .where((n) => n.startsWith('Chapter') || n.startsWith('Side'))
        .toList();
    expect(names(), ['Chapter 1', 'Chapter 2 🔒', 'Side Story 1']);
    expect(tester.widget<NovelCategoriesLine>(find.byType(NovelCategoriesLine)).names, ['Reading', 'Cultivation'],
        reason: 'your categories, in the header');

    expect(find.byTooltip('Refresh chapters'), findsNothing, reason: 'the bar keeps jump and download; the rest is in the menu');
    expect(find.byTooltip('Open in browser'), findsNothing);
    await tester.tap(find.byTooltip('More'));
    await tester.pump(); // the menu opens
    await tester.pump(const Duration(milliseconds: 400)); // and finishes opening
    expect(find.text('Edit title, cover and categories'), findsOneWidget);
    expect(find.text('Open in browser'), findsOneWidget);
    await tester.tap(find.text('Refresh chapters'));
    await settle(12);
    expect(names(), ['Chapter 1', 'Chapter 2', 'Side Story 1']);
    expect(await tester.runAsync(() => services.db.downloadsDao.downloadOf(id, '/c2')), isNull,
        reason: 'the saved preview of the now-unlocked chapter was deleted');
    final novel = (await tester.runAsync(() => services.db.libraryDao.novelById(id)))!;
    expect(await tester.runAsync(() => services.novels.chapterHtml(novel, '/c2')), contains('full text of /c2'));

    await tester.pumpWidget(const SizedBox());
    await settle(5);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
    await tester.pump();
  });
}
