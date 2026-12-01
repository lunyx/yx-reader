// The reader asks for the current chapter and both neighbours at once.
// A test plugin holds each chapter request until all three are in flight
// (or 2 s pass) and reports how many overlapped.
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/reader/reader_screen.dart';

const _plugin = r'''
let inflight = 0, peak = 0, released = false;
exports.default = {
  id: 'tp', name: 'TP', site: 'https://tp.example/', version: '1.0.0',
  popularNovels: async () => [], searchNovels: async () => [],
  parseNovel: async (path) => ({ path, name: 'N', chapters: [] }),
  parseChapter: async (path) => {
    inflight++;
    peak = Math.max(peak, inflight);
    // Once all three have overlapped, every one is released (in whatever order they came).
    if (inflight >= 3) released = true;
    const deadline = Date.now() + 2000;
    while (!released && Date.now() < deadline) await new Promise((r) => setTimeout(r, 20));
    inflight--;
    return '<p>Text of ' + path + ' with ' + peak + ' requests at once.</p>';
  },
};''';

void main() {
  testWidgets('opening a chapter requests it and both neighbours together', (tester) async {
    late AppServices services;
    late Directory dir;
    late String novelId;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_preload_test');
      services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      await services.db.sourcesDao.savePlugin(pluginId: 'tp', name: 'TP', version: '1.0.0', code: _plugin);
      novelId = await services.db.libraryDao.upsertNovel(const NovelInput(pluginId: 'tp', path: '/n', name: 'N'));
      await services.db.libraryDao.replaceChapters(novelId, [
        for (var i = 0; i < 3; i++) ChapterInput(path: '/c/$i', name: 'Chapter ${i + 1}', position: i),
      ]);
    });
    tester.view.physicalSize = const Size(1080, 2000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: MaterialApp(home: ReaderScreen(novelId: novelId, chapterPath: '/c/1')),
    ));
    final text = find.textContaining('Text of /c/1', findRichText: true);
    final stopwatch = Stopwatch()..start();
    while (text.evaluate().isEmpty && stopwatch.elapsed < const Duration(seconds: 6)) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(text, findsOneWidget, reason: 'the current chapter loaded');
    expect(find.textContaining('with 3 requests at once', findRichText: true), findsWidgets,
        reason: 'the chapter and both neighbours were in flight at the same time');
    expect(stopwatch.elapsed, lessThan(const Duration(milliseconds: 1500)), reason: 'nobody waited out the plugin\'s 2 s deadline');

    await tester.pumpWidget(const SizedBox());
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
    await tester.pump();
  });
}
