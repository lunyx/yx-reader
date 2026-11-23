// Reader behaviour with an in-memory database and pre-downloaded chapters
// (no network, no plugin calls).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/app.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/reader/reader_screen.dart';
import 'package:yx_reader/router.dart';
import 'package:yx_reader/settings/app_settings.dart';

String chapterHtml(int n) => [
      for (var p = 0; p < 40; p++)
        '<p>Chapter $n paragraph $p. The young master looked at the ancient sect and smiled as the elders trembled.</p>',
    ].join();

void main() {
  late AppServices services;
  late String novelId;
  late Directory dir;

  /// Services are created and disposed on the real clock (runAsync): the
  /// database and the plugin worker isolate don't run under fake time.
  Future<void> setUpServices(WidgetTester tester) async {
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_reader_test');
      services = await AppServices.create(
        db: AppDatabase.memory(),
        dataDir: dir,
        cookies: MemoryCookieStore(),
        scheduleCleanup: false,
      );
      final lib = services.db.libraryDao;
      novelId = await lib.upsertNovel(const NovelInput(pluginId: 'test', path: '/n', name: 'Test Novel'));
      await lib.replaceChapters(novelId, [
        for (var i = 0; i < 3; i++) ChapterInput(path: '/c/$i', name: 'Chapter ${i + 1}', position: i),
      ]);
      for (var i = 0; i < 3; i++) {
        await services.novels.saveChapter(novelId, '/c/$i', chapterHtml(i + 1), DownloadOrigin.manual);
      }
    });
  }

  Future<void> settle(WidgetTester tester, [int rounds = 10]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tearDownServices(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 5);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
    await tester.pump();
  }

  Future<void> pumpReader(WidgetTester tester, String chapter, {Size size = const Size(1080, 2000)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: MaterialApp(home: ReaderScreen(novelId: novelId, chapterPath: chapter)),
    ));
    await settle(tester, 20);
  }

  testWidgets('opens at the chapter, pages with taps, marks read when the next chapter shows, saves position', (tester) async {
    await setUpServices(tester);
    await pumpReader(tester, '/c/0');
    expect(find.textContaining('Chapter 1 paragraph 0.', findRichText: true), findsOneWidget);
    // Opening at the start shows the chapter title at the top, then the text.
    final titleRect = tester.getRect(find.descendant(of: find.byType(CustomScrollView), matching: find.text('Chapter 1')).hitTestable());
    expect(titleRect.top, greaterThanOrEqualTo(tester.getRect(find.byType(CustomScrollView)).top));
    expect(titleRect.top, lessThan(tester.getRect(find.textContaining('Chapter 1 paragraph 0.', findRichText: true)).top));

    // Tap the right third: one screenful forward.
    await tester.tapAt(const Offset(400, 400));
    await settle(tester);
    expect(find.textContaining('Chapter 1 paragraph 0.', findRichText: true).hitTestable(), findsNothing);

    // Scroll until chapter 2's first paragraph is inside the screen.
    final ch2 = find.textContaining('Chapter 2 paragraph 0.', findRichText: true);
    bool ch2OnScreen() => ch2.evaluate().isNotEmpty && tester.getRect(ch2).top < 800;
    for (var i = 0; i < 60 && !ch2OnScreen(); i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
      await settle(tester, 3);
    }
    expect(ch2OnScreen(), isTrue);
    // Chapter 2 text is visible, but chapter 1 text is still at the top: chapter 1 is current.
    await settle(tester);
    final state = await tester.runAsync(() => services.db.libraryDao.stateOf(novelId, '/c/0'));
    expect(state?.read, isTrue, reason: 'chapter 1 is read once chapter 2 text is visible');

    // Scroll fully into chapter 2, then leave: the position is saved there.
    for (var i = 0; i < 10; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
      await settle(tester, 3);
    }
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
    final resume = await tester.runAsync(() => services.db.libraryDao.continueReading(novelId));
    expect(resume?.chapterPath, '/c/1');
    expect(resume?.posOffset, isNotNull);
    await tearDownServices(tester);
  });

  testWidgets('a mouse or stylus hovering over where the header or footer is shows them; moving off hides them', (tester) async {
    await setUpServices(tester);
    await pumpReader(tester, '/c/0');
    final chapters = find.byTooltip('Chapters').hitTestable();
    expect(chapters, findsNothing, reason: 'hidden at first');
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset(screen.width / 2, screen.height / 2));
    await tester.pump();
    await mouse.moveTo(Offset(screen.width / 2, screen.height - 10)); // over the footer's area
    await settle(tester, 3);
    expect(chapters, findsOneWidget, reason: 'the footer came in');
    await mouse.moveTo(Offset(screen.width / 2, screen.height / 2)); // back over the text
    await settle(tester, 3);
    expect(chapters, findsNothing, reason: 'moving off hides them again');
    await mouse.moveTo(Offset(screen.width / 2, 10)); // over the header's area
    await settle(tester, 3);
    expect(find.byTooltip('Chapters').hitTestable(), findsOneWidget, reason: 'the header brings both');
    await tearDownServices(tester);
  });

  testWidgets('top and bottom margins keep text clear of the screen edges, also after paging', (tester) async {
    await setUpServices(tester);
    const margin = 60.0;
    await tester.runAsync(() => services.db.settingsDao
        .setSetting(readerSettingsKey, const ReaderSettings(verticalPadding: margin, showProgress: false).toJson()));
    await pumpReader(tester, '/c/0');
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    final view = tester.getRect(find.byType(CustomScrollView));
    expect(view.top, margin);
    expect(screen.height - view.bottom, margin);

    await tester.tapAt(Offset(screen.width * 0.9, screen.height / 2));
    await settle(tester);
    // Nothing is painted outside the window: the scroll view clips to it.
    expect(find.textContaining('Chapter 1 paragraph 0.', findRichText: true).hitTestable(), findsNothing);
    await tearDownServices(tester);
  });

  testWidgets('reader controls sit directly above the navigation bar, with no gap (fullscreen, footer on)', (tester) async {
    await setUpServices(tester);
    const navBar = 48.0; // logical px
    tester.view.padding = const FakeViewPadding(bottom: navBar * 2.5);
    tester.view.viewPadding = const FakeViewPadding(bottom: navBar * 2.5);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    await pumpReader(tester, '/c/0');
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;

    await tester.tapAt(Offset(screen.width / 2, screen.height / 2)); // centre: show controls
    await settle(tester, 3);
    final bar = tester.getRect(find.byTooltip('Chapters'));
    expect(screen.height - bar.bottom, closeTo(navBar, 8), reason: 'only the navigation bar (plus button padding) is below the buttons');
    await tearDownServices(tester);
  });

  testWidgets('tapping a note marker shows the note in a popup; the note is not repeated at the end', (tester) async {
    await setUpServices(tester);
    final withNotes = '<p>Li Qiye cried for seven days and seven nights.[1]</p>${chapterHtml(1)}<p>[1] Qi meaning seven, Ye meaning night</p>';
    await tester.runAsync(() => services.novels.saveChapter(novelId, '/c/0', withNotes, DownloadOrigin.manual));
    await pumpReader(tester, '/c/0');
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels;

    // The marker is drawn in the note color (automatic: a blue that suits the background).
    TextSpan? marker;
    for (final rt in tester.widgetList<RichText>(find.byType(RichText))) {
      rt.text.visitChildren((span) {
        if (span is TextSpan && span.text == '[1]') marker = span;
        return marker == null;
      });
    }
    const settings = ReaderSettings();
    expect(marker?.style?.color, settings.accent);
    expect(marker?.style?.color, isNot(settings.text));

    await tester.tapOnText(find.textRange.ofSubstring('[1]'));
    await settle(tester, 3);
    expect(find.text('Note'), findsOneWidget);
    expect(find.descendant(of: find.byType(Dialog), matching: find.byType(Scrollbar)), findsOneWidget,
        reason: 'a long note shows its scroll bar, so it is clear there is more below');
    expect(find.textContaining('Qi meaning seven, Ye meaning night', findRichText: true), findsOneWidget,
        reason: 'the popup shows the note (hiding the end-of-chapter copy is covered in content_test)');
    expect(tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels, scroll, reason: 'the page did not move');

    await tester.tap(find.text('Close'));
    await settle(tester, 3);
    expect(find.text('Note'), findsNothing);

    // A near miss (just right of the marker, in the page-turn zone) still opens the note.
    final paragraph = tester
        .renderObjectList<RenderParagraph>(find.byType(RichText))
        .firstWhere((p) => p.text.toPlainText().contains('[1]'));
    final start = paragraph.text.toPlainText().indexOf('[1]');
    final box = paragraph
        .getBoxesForSelection(TextSelection(baseOffset: start, extentOffset: start + 3))
        .map((b) => b.toRect())
        .reduce((a, c) => a.expandToInclude(c));
    final markerRect = MatrixUtils.transformRect(paragraph.getTransformTo(null), box);
    final nearMiss = markerRect.centerRight + const Offset(10, 4);
    expect(markerRect.contains(nearMiss), isFalse, reason: 'the tap is outside the marker glyphs');
    await tester.tapAt(nearMiss);
    await settle(tester, 3);
    expect(find.text('Note'), findsOneWidget, reason: 'opened from a near miss');
    expect(tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels, scroll, reason: 'no page turn');
    await tester.tap(find.text('Close'));
    await settle(tester, 3);

    // Far from any marker, a tap in the right third still turns the page.
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    await tester.tapAt(Offset(size.width * 0.9, size.height * 0.8));
    await settle(tester, 3);
    expect(find.text('Note'), findsNothing);
    expect(tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels, greaterThan(scroll));
    await tearDownServices(tester);
  });

  testWidgets('tap paging shows whole pages: no half lines, nothing shown twice, cover lifts on scroll', (tester) async {
    await setUpServices(tester);
    await pumpReader(tester, '/c/0');
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    Rect vp() => tester.getRect(find.byType(CustomScrollView));
    double offset() => tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels;
    // The text line at global y: (top, bottom), like the reader computes it.
    (double, double)? lineAt(double y) {
      for (final p in tester.renderObjectList<RenderParagraph>(find.descendant(of: find.byType(CustomScrollView), matching: find.byType(RichText)))) {
        if (!p.attached || !p.hasSize) continue;
        final local = p.globalToLocal(Offset(0, y)).dy;
        if (local < 0 || local >= p.size.height) continue;
        for (final b in p.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: p.text.toPlainText().length),
            boxHeightStyle: ui.BoxHeightStyle.includeLineSpacingMiddle)) {
          if (local >= b.top && local < b.bottom) {
            final o = p.localToGlobal(Offset.zero).dy;
            return (o + b.top, o + b.bottom);
          }
        }
      }
      return null;
    }

    Future<void> tapSide(double x) async {
      await tester.tapAt(Offset(size.width * x, size.height * 0.5));
      await settle(tester, 4);
    }

    final cover = find.byKey(const ValueKey('page-end-cover'));
    // Forward: the first line not fully shown becomes the top line.
    final before = vp();
    final cut = lineAt(before.bottom - 0.5);
    final expected = cut != null && cut.$2 > before.bottom + 0.5 ? cut.$1 : before.bottom;
    final o1 = offset();
    await tapSide(0.9);
    expect(offset() - o1, closeTo(expected - before.top, 1));
    expect(lineAt(vp().top + 0.5)?.$1 ?? vp().top, closeTo(vp().top, 1), reason: 'top line whole');

    // Anything below the last full line is covered, starting at a line top.
    expect(cover, findsOneWidget, reason: 'this layout cuts a line at the bottom edge');
    {
      final coverTop = tester.getRect(cover).top;
      expect(lineAt(coverTop + 0.5)?.$1 ?? coverTop, closeTo(coverTop, 1), reason: 'cover starts at a line');
      expect((lineAt(coverTop - 0.5)?.$2 ?? coverTop) <= coverTop + 1, isTrue, reason: 'last shown line is whole');
      // Next page starts exactly at the covered line.
      final o2 = offset();
      await tapSide(0.9);
      expect(offset() - o2, closeTo(coverTop - vp().top, 1));
    }

    // Backward: the previous page ends where this one started, its top line whole.
    final oldTop = vp().top;
    final o3 = offset();
    await tapSide(0.1);
    final moved = offset() - o3;
    expect(moved, lessThan(0));
    expect(lineAt(vp().top + 0.5)?.$1 ?? vp().top, closeTo(vp().top, 1), reason: 'top line whole after going back');
    final oldTopNow = oldTop - moved; // where the page we left now starts
    final visibleEnd = cover.evaluate().isEmpty ? vp().bottom : tester.getRect(cover).top;
    expect(visibleEnd, lessThanOrEqualTo(oldTopNow + 1), reason: 'nothing from the page we left is shown');

    // Scrolling by hand shows everything again.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -40));
    await settle(tester, 3);
    expect(cover, findsNothing);
    await tearDownServices(tester);
  });

  testWidgets('tap paging is remembered: reopening, a resize and another chapter keep the cover; a hand scroll ends it', (tester) async {
    await setUpServices(tester);
    await pumpReader(tester, '/c/0');
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    final cover = find.byKey(const ValueKey('page-end-cover'));
    Rect vp() => tester.getRect(find.byType(CustomScrollView));
    Future<Object?> setting() => tester.runAsync<Object?>(() => services.db.settingsDao.getSetting('reader.tapPaging'));
    // The text line at global y: (top, bottom), as the reader measures it.
    (double, double)? lineAt(double y) {
      for (final p in tester.renderObjectList<RenderParagraph>(find.descendant(of: find.byType(CustomScrollView), matching: find.byType(RichText)))) {
        if (!p.attached || !p.hasSize) continue;
        final local = p.globalToLocal(Offset(0, y)).dy;
        if (local < 0 || local >= p.size.height) continue;
        for (final b in p.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: p.text.toPlainText().length),
            boxHeightStyle: ui.BoxHeightStyle.includeLineSpacingMiddle)) {
          if (local >= b.top && local < b.bottom) {
            final o = p.localToGlobal(Offset.zero).dy;
            return (o + b.top, o + b.bottom);
          }
        }
      }
      return null;
    }

    // Paging view: a line cut at the bottom edge is covered from its top; with no cut line, nothing is covered.
    var covered = 0;
    void expectPaged(String why) {
      final bottom = vp().bottom;
      final cut = lineAt(bottom - 0.5);
      if (cut != null && cut.$2 > bottom + 0.5) {
        expect(cover, findsOneWidget, reason: '$why: a line is cut at the bottom');
        expect(tester.getRect(cover).top, closeTo(cut.$1, 1), reason: '$why: covered from that line');
        covered++;
      } else {
        expect(cover, findsNothing, reason: '$why: nothing is cut');
      }
    }

    expect(cover, findsNothing, reason: 'not paging yet');
    await tester.tapAt(Offset(size.width * 0.9, size.height * 0.5));
    await settle(tester, 4);
    expectPaged('after a tap-turn');
    expect(await setting(), true);

    // Leave the reader and come back: still paging, so the cover is back.
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 3);
    await pumpReader(tester, '/c/0');
    expectPaged('reopened');

    // A resize (unfolding) reflows the text: the cover follows the new lines.
    tester.view.physicalSize = const Size(1800, 2000);
    await settle(tester, 12);
    expectPaged('after a resize');
    tester.view.physicalSize = const Size(1080, 2000);
    await settle(tester, 12);

    // Opening another chapter (a jump) keeps it too.
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 3);
    await pumpReader(tester, '/c/1');
    expectPaged('another chapter');
    expect(covered, greaterThanOrEqualTo(3), reason: 'these layouts do cut lines, so the cover really came back');

    // Scrolling by hand: no cover, and not paging next time either.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -40));
    await settle(tester, 3);
    expect(cover, findsNothing);
    expect(await setting(), false);
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 3);
    await pumpReader(tester, '/c/1');
    expect(cover, findsNothing, reason: 'the last move was a scroll');
    await tearDownServices(tester);
  });

  testWidgets('chapter list: revisit an earlier chapter from its start, then Resume returns to the saved spot', (tester) async {
    await setUpServices(tester);
    // Furthest point: chapter 3, paragraph 30. Chapter 2 was read.
    final text = List.generate(40, (p) => 'Chapter 3 paragraph $p. The young master looked at the ancient sect and smiled as the elders trembled.').join('\n');
    final offset = text.indexOf('Chapter 3 paragraph 30.');
    await tester.runAsync(() async {
      await services.db.libraryDao.savePosition(novelId, '/c/1',
          TextAnchor(offset: 2000, length: 4000, prefix: 'x', suffix: 'y')); // near the end of chapter 2
      await services.db.libraryDao.setRead(novelId, ['/c/0', '/c/1'], read: true);
      await services.db.libraryDao.savePosition(novelId, '/c/2',
          TextAnchor(offset: offset, length: text.length, prefix: text.substring(offset - 20, offset), suffix: text.substring(offset, offset + 20)));
    });
    // The app's own router, so the real reader route is used.
    late ProviderContainer container;
    tester.view.physicalSize = const Size(1080, 2000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: Consumer(builder: (context, ref, _) {
        container = ProviderScope.containerOf(context);
        return const YxReaderApp();
      }),
    ));
    await settle(tester, 5);
    container.read(routerProvider).push(readerLocation(novelId, '/c/2'));
    await settle(tester, 20);
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    Future<void> showControls() async {
      await tester.tapAt(Offset(size.width / 2, size.height / 2));
      await settle(tester, 3);
    }

    await showControls();
    expect(find.textContaining('Resume'), findsNothing, reason: 'already at the furthest chapter');
    await tester.tap(find.byTooltip('Chapters'));
    await settle(tester, 4);
    expect(find.text('Reading'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, 'Chapter 2'));
    await settle(tester, 20);
    // A read chapter opens at its start, not near its end.
    expect(find.textContaining('Chapter 2 paragraph 0.', findRichText: true).hitTestable(), findsOneWidget);

    await showControls();
    expect(find.text('Resume Ch. 3'), findsOneWidget);
    await tester.tap(find.text('Resume Ch. 3'));
    await settle(tester, 20);
    expect(find.textContaining('Chapter 3 paragraph 30.', findRichText: true).hitTestable(), findsOneWidget,
        reason: 'back at the saved spot');

    // Picking another chapter in the list changes the chapter too.
    await showControls();
    await tester.tap(find.byTooltip('Chapters'));
    await settle(tester, 8);
    await tester.tap(find.widgetWithText(ListTile, 'Chapter 2'));
    await settle(tester, 20);
    expect(find.textContaining('Chapter 3 paragraph 30.', findRichText: true).hitTestable(), findsNothing);
    await tearDownServices(tester);
  });

  testWidgets('search: read text only, numbered in reading order from the current position; highlighted; across chapters', (tester) async {
    await setUpServices(tester);
    // Read up to chapter 3, paragraph 10; chapters 1 and 2 are read.
    final text3 = List.generate(40, (p) => 'Chapter 3 paragraph $p. The young master looked at the ancient sect and smiled as the elders trembled.').join('\n');
    final at = text3.indexOf('Chapter 3 paragraph 10.');
    await tester.runAsync(() async {
      await services.db.libraryDao.setRead(novelId, ['/c/0', '/c/1'], read: true);
      await services.db.libraryDao.savePosition(novelId, '/c/2',
          TextAnchor(offset: at, length: text3.length, prefix: text3.substring(at - 20, at), suffix: text3.substring(at, at + 20)));
    });
    await pumpReader(tester, '/c/1'); // chapter 2; chapters 1 and 3 load around it
    await settle(tester, 10);
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    await tester.tapAt(Offset(size.width / 2, size.height / 2)); // controls
    await settle(tester, 3);
    await tester.tap(find.byTooltip('Search'));
    await settle(tester, 3);
    await tester.enterText(find.byType(TextField), 'paragraph 5.');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await settle(tester, 8);

    // Chapter 1's match comes first in reading order; the search starts at
    // chapter 2's, where reading is.
    expect(find.text('2 of 3'), findsOneWidget);
    expect(find.textContaining('Chapter 2 paragraph 5.', findRichText: true).hitTestable(), findsOneWidget);
    // The current match is highlighted.
    final highlighted = <String>[];
    for (final rt in tester.widgetList<RichText>(find.byType(RichText))) {
      rt.text.visitChildren((span) {
        if (span is TextSpan && span.style?.backgroundColor != null) highlighted.add(span.text ?? '');
        return true;
      });
    }
    expect(highlighted, contains('paragraph 5.'));

    await tester.tap(find.byTooltip('Next result'));
    await settle(tester, 12);
    expect(find.textContaining('Chapter 3 paragraph 5.', findRichText: true).hitTestable(), findsOneWidget, reason: 'crossed into chapter 3');
    expect(find.text('3 of 3'), findsOneWidget);

    // No wrapping: at the last result, Next is disabled.
    expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.keyboard_arrow_down)).onPressed, isNull);
    await tester.tap(find.byTooltip('Previous result'));
    await settle(tester, 12);
    await tester.tap(find.byTooltip('Previous result'));
    await settle(tester, 12);
    expect(find.textContaining('Chapter 1 paragraph 5.', findRichText: true).hitTestable(), findsOneWidget);
    expect(find.text('1 of 3'), findsOneWidget);
    expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.keyboard_arrow_up)).onPressed, isNull,
        reason: 'and Previous at the first');

    // Matches past the furthest point read are counted, not shown or reachable.
    await tester.enterText(find.byType(TextField), 'paragraph 20.');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await settle(tester, 8);
    expect(find.textContaining('of 2 · 1 unread'), findsOneWidget, reason: "chapter 3's paragraph 20 is past paragraph 10");
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byTooltip('Next result'), warnIfMissed: false); // disabled at the last readable result
      await settle(tester, 12);
      expect(find.textContaining('Chapter 3 paragraph 20.', findRichText: true).hitTestable(), findsNothing,
          reason: 'never jumps into unread text');
    }

    await tester.tap(find.byTooltip('Close search'));
    await settle(tester, 3);
    expect(find.byTooltip('Next result'), findsNothing);
    await tearDownServices(tester);
  });

  testWidgets('restores the saved position inside a chapter', (tester) async {
    await setUpServices(tester);
    final text = List.generate(40, (p) => 'Chapter 2 paragraph $p. The young master looked at the ancient sect and smiled as the elders trembled.').join('\n');
    final offset = text.indexOf('Chapter 2 paragraph 30.');
    await tester.runAsync(() => services.db.libraryDao.savePosition(
        novelId,
        '/c/1',
        TextAnchor(offset: offset, length: text.length, prefix: text.substring(offset - 20, offset), suffix: text.substring(offset, offset + 20))));
    await pumpReader(tester, '/c/1');
    expect(find.textContaining('Chapter 2 paragraph 30.', findRichText: true).hitTestable(), findsOneWidget);
    expect(find.textContaining('Chapter 2 paragraph 5.', findRichText: true).hitTestable(), findsNothing);
    // The previous chapter is loaded above without moving the text.
    expect(find.textContaining('Chapter 2 paragraph 30.', findRichText: true).hitTestable(), findsOneWidget);
    await tearDownServices(tester);
  });

  testWidgets('unfolding and folding keep the same paragraph at the top; footer shows progress', (tester) async {
    await setUpServices(tester);
    final text = List.generate(40, (p) => 'Chapter 2 paragraph $p. The young master looked at the ancient sect and smiled as the elders trembled.').join('\n');
    final offset = text.indexOf('Chapter 2 paragraph 20.');
    await tester.runAsync(() => services.db.libraryDao.savePosition(
        novelId,
        '/c/1',
        TextAnchor(offset: offset, length: text.length, prefix: text.substring(offset - 20, offset), suffix: text.substring(offset, offset + 20))));
    // Folded: a narrow phone screen.
    await pumpReader(tester, '/c/1', size: const Size(900, 2100));
    final p20 = find.textContaining('Chapter 2 paragraph 20.', findRichText: true);
    double topOf(Finder f) => tester.getRect(f).top;
    expect(topOf(p20), inInclusiveRange(-1, 40));
    expect(find.textContaining('%'), findsOneWidget, reason: 'progress footer');
    final footer = tester.widget<Text>(find.textContaining('%')).data!;
    expect(int.parse(footer.replaceAll('%', '')), inInclusiveRange(40, 60), reason: 'paragraph 20 of 40 is about halfway');

    // Unfold: much wider, so text re-wraps into fewer lines.
    tester.view.physicalSize = const Size(2200, 1900);
    await settle(tester, 15);
    expect(topOf(p20), inInclusiveRange(-1, 40), reason: 'same paragraph at the top after unfolding');

    // Fold again.
    tester.view.physicalSize = const Size(900, 2100);
    await settle(tester, 15);
    expect(topOf(p20), inInclusiveRange(-1, 40), reason: 'same paragraph at the top after folding');
    await tearDownServices(tester);
  });

  testWidgets('the previous chapter reads top to bottom when opening a later chapter', (tester) async {
    await setUpServices(tester);
    await pumpReader(tester, '/c/1'); // open chapter 2 from its start
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 350)); // scroll up across the boundary
    await settle(tester, 3);
    double top(String text) => tester.getRect(find.textContaining(text, findRichText: true).first).top;
    expect(top('Chapter 1 paragraph 38.'), lessThan(top('Chapter 1 paragraph 39.')));
    expect(top('Chapter 1 paragraph 39.'), lessThan(tester.getRect(find.text('Chapter 2').first).top),
        reason: 'chapter 1 ends above the chapter 2 heading');
    expect(tester.getRect(find.text('Chapter 2').first).top, lessThan(top('Chapter 2 paragraph 0.')));
    await tearDownServices(tester);
  });

  testWidgets('paragraphs above a saved mid-chapter position are in order', (tester) async {
    await setUpServices(tester);
    final text = List.generate(40, (p) => 'Chapter 2 paragraph $p. The young master looked at the ancient sect and smiled as the elders trembled.').join('\n');
    final offset = text.indexOf('Chapter 2 paragraph 20.');
    await tester.runAsync(() => services.db.libraryDao.savePosition(novelId, '/c/1',
        TextAnchor(offset: offset, length: text.length, prefix: text.substring(offset - 20, offset), suffix: text.substring(offset, offset + 20))));
    await pumpReader(tester, '/c/1');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 500));
    await settle(tester, 3);
    final p17 = find.textContaining('Chapter 2 paragraph 17.', findRichText: true);
    final p18 = find.textContaining('Chapter 2 paragraph 18.', findRichText: true);
    expect(tester.getRect(p17).top, lessThan(tester.getRect(p18).top));
    await tearDownServices(tester);
  });
}
