// Tap paging never leaves visible text cut at the top edge or at the cover:
// across chapter titles, headings, scene breaks and paragraph ends, going
// forward and back, after chapter jumps and while stepping through search results.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/reader/reader_screen.dart';

/// Chapters with a heading, paragraphs of varied length and scene breaks.
String chapterHtml(int n) {
  final out = StringBuffer('<h2>Part $n</h2>');
  for (var p = 0; p < 14; p++) {
    final words = 6 + (n * 7 + p * 13) % 45;
    out.write('<p>${List.generate(words, (w) => w == 0 ? 'Ch$n-p$p' : 'word$w').join(' ')}.</p>');
    if (p % 5 == 4) out.write('<hr>');
  }
  return out.toString();
}

void main() {
  late AppServices services;
  late String novelId;
  late Directory dir;

  Future<void> settle(WidgetTester tester, [int rounds = 8]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> setUp(WidgetTester tester) async {
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_paging_edges');
      services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      final lib = services.db.libraryDao;
      novelId = await lib.upsertNovel(const NovelInput(pluginId: 'test', path: '/n', name: 'Edges'));
      await lib.replaceChapters(novelId, [for (var i = 0; i < 6; i++) ChapterInput(path: '/c/$i', name: 'Chapter ${i + 1}', position: i)]);
      for (var i = 0; i < 6; i++) {
        await services.novels.saveChapter(novelId, '/c/$i', chapterHtml(i + 1), DownloadOrigin.manual);
      }
    });
  }

  Future<void> tearDown(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 5);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
    await tester.pump();
  }

  Future<void> open(WidgetTester tester, String chapter, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 2.5;
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 2);
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: MaterialApp(home: ReaderScreen(novelId: novelId, chapterPath: chapter)),
    ));
    await settle(tester, 20);
  }

  /// Visible text (glyphs) straddling the top edge or the end of the visible part (cover or bottom).
  List<String> cuts(WidgetTester tester) {
    final vp = tester.getRect(find.byType(CustomScrollView));
    final cover = find.byKey(const ValueKey('page-end-cover'));
    final end = cover.evaluate().isEmpty ? vp.bottom : tester.getRect(cover).top;
    final out = <String>[];
    for (final p in tester.renderObjectList<RenderParagraph>(find.descendant(of: find.byType(CustomScrollView), matching: find.byType(RichText)))) {
      if (!p.attached || !p.hasSize) continue;
      final text = p.text.toPlainText();
      if (text.isEmpty) continue;
      final origin = p.localToGlobal(Offset.zero);
      for (final b in p.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: text.length), boxHeightStyle: ui.BoxHeightStyle.tight)) {
        final top = origin.dy + b.top, bottom = origin.dy + b.bottom;
        final label = text.length > 24 ? '${text.substring(0, 24)}…' : text;
        if (top < vp.top - 0.5 && bottom > vp.top + 0.5) out.add('top edge cuts "$label" (${top.toStringAsFixed(1)}..${bottom.toStringAsFixed(1)} vs ${vp.top})');
        if (top < end - 0.5 && bottom > end + 0.5) out.add('page end cuts "$label" (${top.toStringAsFixed(1)}..${bottom.toStringAsFixed(1)} vs $end)');
      }
    }
    return out;
  }

  /// The line at the top of the screen: its paragraph's text and where the line sits in it.
  (String, double)? topLine(WidgetTester tester) {
    final vp = tester.getRect(find.byType(CustomScrollView));
    for (final p in tester.renderObjectList<RenderParagraph>(find.descendant(of: find.byType(CustomScrollView), matching: find.byType(RichText)))) {
      if (!p.attached || !p.hasSize) continue;
      final top = p.localToGlobal(Offset.zero).dy;
      final local = vp.top + 1 - top;
      if (local < 0 || local >= p.size.height) continue;
      final text = p.text.toPlainText();
      for (final b in p.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: text.length), boxHeightStyle: ui.BoxHeightStyle.tight)) {
        if (local >= b.top - 6 && local < b.bottom + 6) return (text, b.top);
      }
    }
    return null;
  }

  /// Where a remembered line is now (global top of its glyphs), if on screen.
  double? findLine(WidgetTester tester, (String, double) line) {
    for (final p in tester.renderObjectList<RenderParagraph>(find.descendant(of: find.byType(CustomScrollView), matching: find.byType(RichText)))) {
      if (!p.attached || !p.hasSize || p.text.toPlainText() != line.$1) continue;
      return p.localToGlobal(Offset.zero).dy + line.$2;
    }
    return null;
  }

  Future<void> tap(WidgetTester tester, double x) async {
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    await tester.tapAt(Offset(size.width * x, size.height * 0.5));
    await settle(tester, 8); // the whole turn: the scroll, then the final measuring and cover

  }

  for (final size in const [Size(1080, 2000), Size(1080, 1937), Size(1200, 2133)]) {
    testWidgets('paging forward and back across chapters cuts nothing (${size.width.toInt()}x${size.height.toInt()})', (tester) async {
      await setUp(tester);
      addTearDown(tester.view.reset);
      await open(tester, '/c/2', size);
      final problems = <String>[];
      for (var i = 0; i < 18; i++) {
        await tap(tester, 0.9);
        problems.addAll(cuts(tester).map((c) => 'forward $i: $c'));
      }
      for (var i = 0; i < 40; i++) {
        final was = topLine(tester);
        await tap(tester, 0.1);
        problems.addAll(cuts(tester).map((c) => 'back $i: $c'));
        // Everything from where the page we left started is covered (or below the screen).
        if (was != null) {
          final vp = tester.getRect(find.byType(CustomScrollView));
          final cover = find.byKey(const ValueKey('page-end-cover'));
          final visibleEnd = cover.evaluate().isEmpty ? vp.bottom : tester.getRect(cover).top;
          final at = findLine(tester, was);
          if (at != null && at < visibleEnd - 0.5) problems.add('back $i: the line the old page started with is still visible ("${was.$1.substring(0, 12)}" at $at, visible to $visibleEnd)');
        }
      }
      expect(problems, isEmpty);
      await tearDown(tester);
    });
  }

  testWidgets('after a page turn, opening chapters and stepping through search results cuts nothing', (tester) async {
    await setUp(tester);
    addTearDown(tester.view.reset);
    const size = Size(1080, 1937);
    await open(tester, '/c/1', size);
    final problems = <String>[];
    for (var i = 0; i < 4; i++) {
      await tap(tester, 0.9); // tap paging on, and a mid-chapter position saved
    }
    for (final chapter in ['/c/3', '/c/1', '/c/4']) {
      await open(tester, chapter, size);
      problems.addAll(cuts(tester).map((c) => 'opened $chapter: $c'));
    }
    // Search: step through results.
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    await tester.tapAt(Offset(screen.width / 2, screen.height / 2)); // controls
    await settle(tester, 3);
    await tester.tap(find.byTooltip('Search'));
    await settle(tester, 3);
    await tester.enterText(find.byType(TextField), 'word3');
    await settle(tester, 6);
    for (var i = 0; i < 6; i++) {
      problems.addAll(cuts(tester).map((c) => 'search result $i: $c'));
      final next = find.byTooltip('Next result');
      if (next.evaluate().isEmpty) break;
      await tester.tap(next);
      await settle(tester, 6);
    }
    expect(problems, isEmpty);
    await tearDown(tester);
  });

  testWidgets('turning back at the very start of the first chapter leaves the page as it is (tap, wheel, Page Up)', (tester) async {
    await setUp(tester);
    addTearDown(tester.view.reset);
    await open(tester, '/c/0', const Size(1080, 1937));
    // Where the first paragraph sits (the screen's top is the chapter title's margin, not a line).
    double? firstParagraph() {
      for (final p in tester.renderObjectList<RenderParagraph>(find.descendant(of: find.byType(CustomScrollView), matching: find.byType(RichText)))) {
        if (p.attached && p.hasSize && p.text.toPlainText().startsWith('Ch1-p0 ')) return p.localToGlobal(Offset.zero).dy;
      }
      return null;
    }

    final start = firstParagraph();
    expect(start, isNotNull);
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    final cover = find.byKey(const ValueKey('page-end-cover'));
    Future<void> check(String how) async {
      expect(cover, findsNothing, reason: '$how at the start covered the page (nothing to go back to)');
      expect(firstParagraph(), start, reason: '$how at the start moved the text');
    }

    await tap(tester, 0.1);
    await check('a back tap');
    await tester.sendEventToBinding(PointerScrollEvent(position: Offset(screen.width / 2, screen.height / 2), scrollDelta: const Offset(0, -120)));
    await settle(tester, 8);
    await check('the wheel');
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await settle(tester, 8);
    await check('Page Up');
    await tearDown(tester);
  });

  testWidgets('paging forward to the very end shows the last lines, and a further turn changes nothing', (tester) async {
    await setUp(tester);
    addTearDown(tester.view.reset);
    await open(tester, '/c/5', const Size(1080, 1937));
    final cover = find.byKey(const ValueKey('page-end-cover'));
    // The last paragraph's bottom must end up above the cover (or the screen's bottom).
    bool lastVisible() {
      final vp = tester.getRect(find.byType(CustomScrollView));
      final end = cover.evaluate().isEmpty ? vp.bottom : tester.getRect(cover).top;
      for (final p in tester.renderObjectList<RenderParagraph>(find.descendant(of: find.byType(CustomScrollView), matching: find.byType(RichText)))) {
        if (!p.attached || !p.hasSize || !p.text.toPlainText().startsWith('Ch6-p13 ')) continue;
        final top = p.localToGlobal(Offset.zero).dy;
        return top >= vp.top - 0.5 && top + p.size.height <= end + 0.5;
      }
      return false;
    }

    for (var i = 0; i < 12 && !lastVisible(); i++) {
      await tap(tester, 0.9);
    }
    expect(lastVisible(), isTrue, reason: 'paging forward never uncovered the end of the last chapter');
    await tap(tester, 0.9);
    expect(lastVisible(), isTrue, reason: 'a turn past the end hid the last lines');
    await tearDown(tester);
  });
}
