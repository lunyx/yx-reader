// Images in the reader: shown, a link, or hidden; space reserved; long-press to enlarge.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/reader/reader_image.dart';
import 'package:yx_reader/reader/reader_screen.dart';
import 'package:yx_reader/settings/app_settings.dart';

final _png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52, 0, 0, 1, 144, 0, 0, 0, 200, ...List.filled(200, 1)]);

void main() {
  late AppServices services;
  late Directory dir;
  late String id;
  var completer = Completer<Uint8List?>();

  Future<void> settle(WidgetTester tester, [int rounds = 10]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(WidgetTester tester, ImageMode mode) async {
    tester.view.physicalSize = const Size(1080, 2000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    completer = Completer<Uint8List?>();
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_reader_images');
      services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      services.images.bookImageBytes = (_) async => (await completer.future)!;
      final lib = services.db.libraryDao;
      id = await lib.upsertNovel(const NovelInput(pluginId: 'test', path: '/n', name: 'N'));
      await lib.replaceChapters(id, [const ChapterInput(path: '/c/0', name: 'Chapter 1', position: 0)]);
      await services.novels.saveChapter(
          id, '/c/0', '<p>before the picture</p><img src="epub-image:Book/Vol 1.epub|a.png" width="400" height="200"><p>after the picture</p>', DownloadOrigin.manual);
      await services.db.settingsDao.setSetting(readerSettingsKey, ReaderSettings(imageMode: mode).toJson());
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: MaterialApp(home: ReaderScreen(novelId: id, chapterPath: '/c/0')),
    ));
    await settle(tester, 15);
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

  testWidgets('always: the space is reserved from the size the book gives, before and after the image loads', (tester) async {
    await open(tester, ImageMode.always);
    final box = find.byType(ReaderImage);
    expect(box, findsOneWidget);
    final before = tester.getSize(box);
    expect(before.height, closeTo(before.width / 2, 1), reason: '400 x 200: twice as wide as high');
    expect(find.byType(CircularProgressIndicator), findsWidgets, reason: 'still loading');

    completer.complete(_png);
    await settle(tester, 5);
    expect(find.byType(Image), findsOneWidget);
    expect(tester.getSize(box), before, reason: 'nothing moved when it arrived');
    await close(tester);
  });

  testWidgets('show a link: a button first; tapping loads the image', (tester) async {
    await open(tester, ImageMode.link);
    expect(find.text('Show image'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    completer.complete(_png);
    await tester.tap(find.text('Show image'));
    await settle(tester, 5);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Show image'), findsNothing);
    await close(tester);
  });

  testWidgets('hide all: no image and no button, the text runs on', (tester) async {
    await open(tester, ImageMode.hide);
    expect(find.byType(ReaderImage), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(find.text('Show image'), findsNothing);
    expect(find.textContaining('after the picture', findRichText: true), findsOneWidget);
    await close(tester);
  });

  testWidgets('long-press opens the image full screen, where it can be zoomed', (tester) async {
    await open(tester, ImageMode.always);
    completer.complete(_png);
    await settle(tester, 5);
    await tester.longPress(find.byType(Image));
    await settle(tester, 5);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await close(tester);
  });
}
