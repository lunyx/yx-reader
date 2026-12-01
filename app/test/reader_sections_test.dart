// The reader with sections: the column is one section and ends with a card.
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/book_folders/folder_access.dart';
import 'package:yx_reader/book_folders/book_folder_source.dart';
import 'package:yx_reader/novel/sections.dart';
import 'package:yx_reader/reader/reader_screen.dart';

import 'support/epub_builder.dart';
import 'support/book_folder.dart';

String html(int n) => [for (var p = 0; p < 40; p++) '<p>Chapter $n paragraph $p. The young master looked at the ancient sect and smiled.</p>'].join();

void main() {
  late AppServices services;
  late String id;
  late Directory dir;

  Future<void> settle(WidgetTester tester, [int rounds = 10]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Volume 1: chapters 1-2; Volume 2: chapter 3 (the last one).
  Future<void> open(WidgetTester tester, String chapter, {bool grouped = true, String status = 'Ongoing'}) async {
    tester.view.physicalSize = const Size(1080, 2000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_reader_sections');
      services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      final lib = services.db.libraryDao;
      id = await lib.upsertNovel(NovelInput(pluginId: 'test', path: '/n', name: 'N', status: status));
      await lib.replaceChapters(id, [
        for (var i = 0; i < 3; i++) ChapterInput(path: '/c/$i', name: 'Chapter ${i + 1}', position: i, section: i < 2 ? 'Volume 1' : 'Volume 2'),
      ]);
      for (var i = 0; i < 3; i++) {
        await services.novels.saveChapter(id, '/c/$i', html(i + 1), DownloadOrigin.manual);
      }
      if (grouped) await services.db.settingsDao.setSetting(chapterListSettingsKey, {'groupOnlineBySection': true});
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: MaterialApp(home: ReaderScreen(novelId: id, chapterPath: chapter)),
    ));
    await settle(tester, 20);
  }

  Future<void> toEnd(WidgetTester tester) async {
    for (var i = 0; i < 80; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await settle(tester, 2);
    }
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

  testWidgets('at the end of a section: a card with a button to the next one; its last chapter is marked read', (tester) async {
    await open(tester, '/c/1');
    await toEnd(tester);
    expect(find.text('End of Volume 1'), findsOneWidget);
    expect(find.text('Continue to Volume 2'), findsOneWidget);
    expect(find.textContaining('Chapter 3 paragraph', findRichText: true), findsNothing, reason: 'the next section is not part of the column');
    expect((await tester.runAsync(() => services.db.libraryDao.stateOf(id, '/c/1')))?.read, isTrue, reason: 'the card marks the last chapter read');
    await close(tester);
  });

  testWidgets('a section reads on within itself: chapter 1 runs into chapter 2', (tester) async {
    await open(tester, '/c/0');
    await toEnd(tester);
    expect(find.text('End of Volume 1'), findsOneWidget);
    expect((await tester.runAsync(() => services.db.libraryDao.stateOf(id, '/c/0')))?.read, isTrue);
    await close(tester);
  });

  testWidgets('at the start of a later section: a card with a button back to the previous one', (tester) async {
    await open(tester, '/c/2');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 600)); // scroll up from the chapter title
    await settle(tester, 3);
    expect(find.text('Start of Volume 2'), findsOneWidget);
    expect(find.text('Back to Volume 1'), findsOneWidget);
    await close(tester);
    await open(tester, '/c/0');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 600));
    await settle(tester, 3);
    expect(find.textContaining('Start of'), findsNothing, reason: 'the first section has nothing before it');
    await close(tester);
  });

  testWidgets('the title names the section when grouped', (tester) async {
    await open(tester, '/c/2');
    expect(find.text('Volume 2 · Chapter 3'), findsWidgets);
    await close(tester);
  });

  testWidgets('end of the novel: the card follows the status, and marks the last chapter read', (tester) async {
    await open(tester, '/c/2', status: 'Completed');
    await toEnd(tester);
    expect(find.text('The End'), findsOneWidget);
    expect(find.textContaining('Continue to'), findsNothing);
    expect((await tester.runAsync(() => services.db.libraryDao.stateOf(id, '/c/2')))?.read, isTrue);
    await close(tester);
  });

  testWidgets('not grouped: one column through every chapter, no section card', (tester) async {
    await open(tester, '/c/1', grouped: false);
    await toEnd(tester);
    expect(find.text("You're all caught up"), findsOneWidget);
    expect(find.textContaining('End of Volume'), findsNothing);
    expect(find.textContaining('Chapter 3 paragraph', findRichText: true), findsWidgets, reason: 'ran into the next section');
    await close(tester);
  });

  testWidgets('a local book: always grouped by volume, and the last volume just ends', (tester) async {
    tester.view.physicalSize = const Size(1080, 2000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    late Directory root;
    late String novelId, lastChapter;
    await tester.runAsync(() async {
      root = await Directory.systemTemp.createTemp('yx_local_reader');
      dir = await Directory.systemTemp.createTemp('yx_local_reader_data');
      for (final v in ['Vol 1', 'Vol 2']) {
        final folder = Directory('${root.path}/Book')..createSync(recursive: true);
        File('${folder.path}/$v.epub').writeAsBytesSync(buildEpub(
          docs: [Doc('c.xhtml', [for (var p = 0; p < 40; p++) '<p>$v paragraph $p. The young master looked at the ancient sect.</p>'].join())],
          toc: tocOf([('$v chapter', 'c.xhtml')]),
        ));
      }
      services = await AppServices.create(
          db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false, folderAccess: _PickFolder(root.path));
      await enableLocalFolder(services);
      novelId = await services.novels.openNovel(localFolderId, 'Book');
      lastChapter = (await services.db.libraryDao.watchChapters(novelId).first).last.chapter.path;
    });
    id = novelId;
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: MaterialApp(home: ReaderScreen(novelId: novelId, chapterPath: lastChapter)),
    ));
    // The book is read from real files: wait for it as long as it takes.
    for (var i = 0; i < 100 && find.text('Vol 2 · Vol 2 chapter').evaluate().isEmpty; i++) {
      await settle(tester, 1);
    }
    expect(find.text('Vol 2 · Vol 2 chapter'), findsWidgets, reason: 'grouped without any setting: the title names the volume');
    await toEnd(tester);
    expect(find.text('End of Vol 2'), findsOneWidget);
    expect(find.text('No more chapters yet'), findsNothing);
    expect(find.textContaining('Continue to'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 5);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
      await root.delete(recursive: true);
    });
    await tester.pump();
  });

  test('end-of-novel text by status', () {
    expect(endOfNovelText('Ongoing'), "You're all caught up");
    expect(endOfNovelText('Completed'), 'The End');
    expect(endOfNovelText('On Hiatus'), 'On Hiatus');
    expect(endOfNovelText('Unknown'), 'No more chapters yet');
  });
}

class _PickFolder extends FileSystemFolderAccess {
  _PickFolder(this.path);
  final String path;
  @override
  Future<PickedFolder?> pick() async => PickedFolder(id: path, display: path);
}
