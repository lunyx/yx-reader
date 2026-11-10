import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/settings/storage_screen.dart';

void main() {
  test('formatBytes', () {
    expect(formatBytes(512), '512 B');
    expect(formatBytes(1536), '1.5 KB');
    expect(formatBytes(250 * 1024 * 1024), '250 MB');
    expect(formatBytes(2048 * 1024 * 1024), '2.0 GB');
  });

  testWidgets('storage screen: usage by kind and by novel; deleting saved chapters keeps downloads', (tester) async {
    late AppServices services;
    late Directory dir;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_storage_screen');
      services = await AppServices.create(
          db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      await services.db.sourcesDao.savePlugin(pluginId: 'wuxiaworld', name: 'Wuxia World', version: '1', code: '');
      final id = await services.db.libraryDao.upsertNovel(const NovelInput(pluginId: 'wuxiaworld', path: '/n', name: 'Emperor’s Domination'));
      await services.novels.saveChapter(id, '/1', '<p>one</p>', DownloadOrigin.manual);
      await services.novels.saveChapter(id, '/2', '<p>two</p>', DownloadOrigin.read);
      await services.novels.saveChapter(id, '/3', '<p>three</p>', DownloadOrigin.read);
    });
    Future<void> settle([int rounds = 8]) async {
      for (var i = 0; i < rounds; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: const MaterialApp(home: StorageScreen()),
    ));
    await settle();
    expect(find.textContaining('1 chapter you downloaded · never removed automatically'), findsOneWidget);
    expect(find.text('2 chapters kept by "Save chapters as you read"'), findsOneWidget);
    expect(find.text('Emperor’s Domination'), findsOneWidget);
    expect(find.text('Wuxia World · 1 downloaded, 2 auto-saved'), findsOneWidget, reason: 'the source tells apart the same novel from different sites');

    await tester.tap(find.text('Delete auto-saved chapters'));
    await settle(3);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await settle();
    expect(find.text('Deleted 2 chapters'), findsOneWidget);
    expect(find.text('0 chapters kept by "Save chapters as you read"'), findsOneWidget);
    expect(find.text('Wuxia World · 1 chapter downloaded'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5)); // snackbar timers
    await settle(5);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
    await tester.pump();
  });
}
