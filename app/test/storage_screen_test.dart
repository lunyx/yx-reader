import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/book_folders/folder_access.dart';
import 'package:yx_reader/settings/storage_screen.dart';

import 'support/epub_builder.dart';
import 'support/book_folder.dart';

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

    // Reset reading progress for one title, from its row.
    await tester.pump(const Duration(seconds: 5)); // the earlier snackbar goes away
    await settle(3);
    await tester.runAsync(() async {
      final id = (await services.db.libraryDao.novelBySource('wuxiaworld', '/n'))!.id;
      await services.db.libraryDao.setRead(id, ['/1', '/2'], read: true);
    });
    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000); // pull to refresh
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await settle();
    expect(find.text('Wuxia World · 1 chapter downloaded · 2 read'), findsOneWidget);
    await tester.tap(find.text('Wuxia World · 1 chapter downloaded · 2 read'));
    await settle(3);
    await tester.pump(const Duration(seconds: 1)); // the sheet finishes sliding up
    await tester.tap(find.text('Reset reading progress'));
    await settle(3);
    await tester.tap(find.widgetWithText(FilledButton, 'Reset'));
    await settle();
    expect(find.text('Wuxia World · 1 chapter downloaded'), findsOneWidget);
    final id = (await tester.runAsync(() => services.db.libraryDao.novelBySource('wuxiaworld', '/n')))!.id;
    expect(await tester.runAsync(() => services.db.libraryDao.continueChapter(id)), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5)); // snackbar timers
    await settle(5);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
    await tester.pump();
  });

  testWidgets('storage screen: Local books remembered can be forgotten, which the next read shows in the log', (tester) async {
    late AppServices services;
    late Directory dir, root;
    final log = <String>[];
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_storage_local');
      root = await Directory.systemTemp.createTemp('yx_storage_local_books');
      Directory('${root.path}/Book').createSync();
      File('${root.path}/Book/Vol 1.epub').writeAsBytesSync(buildEpub(
        docs: [Doc('c.xhtml', '<p>${'The young master looked at the ancient sect. ' * 3}</p>')],
        toc: tocOf([('One', 'c.xhtml')]),
      ));
      services = await AppServices.create(
          db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false, folderAccess: _Pick(root.path));
      services.log.addListener(() {});
      await enableLocalFolder(services);
      await services.bookFolders.parseNovel('local', 'Book');
      log.addAll(services.log.entries.map((e) => e.message));
    });
    Future<void> settle([int rounds = 8]) async {
      for (var i = 0; i < rounds; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    expect(log.where((m) => m.startsWith('Local: read Vol 1.epub')), hasLength(1));
    expect(log.firstWhere((m) => m.startsWith('Local: read Vol 1.epub')), allOf(contains('read in'), contains('hashed and parsed in'), contains('1 chapters'), contains('new')));
    expect(log.any((m) => m.startsWith('Local: Book: 1 files checked in')), isTrue);

    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: const MaterialApp(home: StorageScreen()),
    ));
    await settle();
    expect(find.textContaining('1 book remembered'), findsOneWidget);
    await tester.tap(find.text('Scanned book folders'));
    await settle(3);
    await tester.tap(find.widgetWithText(FilledButton, 'Forget'));
    await settle();
    expect(find.text('Forgot 1 book'), findsOneWidget);
    expect(find.textContaining('Nothing remembered'), findsOneWidget);
    expect(await tester.runAsync(() => services.bookFolders.rememberedCount()), 0);

    await tester.runAsync(() async {
      services.log.clear();
      await services.bookFolders.parseNovel('local', 'Book');
    });
    expect(services.log.entries.any((e) => e.message.startsWith('Local: read Vol 1.epub') && e.message.endsWith('new')), isTrue, reason: 'read in full again, like the first import');
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
      await root.delete(recursive: true);
    });
  });
}

class _Pick extends FileSystemFolderAccess {
  _Pick(this.path);
  final String path;
  @override
  Future<PickedFolder?> pick() async => PickedFolder(id: path, display: path);
}
