// Page turns from the keyboard, mouse and volume buttons, only with the reader fully focused.
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/reader/reader_screen.dart';
import 'package:yx_reader/settings/app_settings.dart';

String html(int n) => [for (var p = 0; p < 80; p++) '<p>Chapter $n paragraph $p. The young master looked at the ancient sect and smiled as the elders trembled.</p>'].join();

void main() {
  late AppServices services;
  late Directory dir;
  final volumeCalls = <Object?>[];

  Future<void> settle(WidgetTester tester, [int rounds = 8]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(WidgetTester tester, {ReaderSettings settings = const ReaderSettings()}) async {
    tester.view.physicalSize = const Size(1080, 2000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    volumeCalls.clear();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('yx_reader/volume_keys'), (call) async {
      if (call.method == 'setActive') volumeCalls.add(call.arguments);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('yx_reader/volume_keys'), null));
    late String id;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_reader_nav');
      services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      final lib = services.db.libraryDao;
      id = await lib.upsertNovel(const NovelInput(pluginId: 'test', path: '/n', name: 'N'));
      await lib.replaceChapters(id, [for (var i = 0; i < 3; i++) ChapterInput(path: '/c/$i', name: 'Chapter ${i + 1}', position: i)]);
      for (var i = 0; i < 3; i++) {
        await services.novels.saveChapter(id, '/c/$i', html(i + 1), DownloadOrigin.manual);
      }
      await services.db.settingsDao.setSetting(readerSettingsKey, settings.toJson());
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: MaterialApp(home: ReaderScreen(novelId: id, chapterPath: '/c/0')),
    ));
    await settle(tester, 15);
  }

  double offset(WidgetTester tester) =>
      tester.state<ScrollableState>(find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first).position.pixels;

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 4);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
    await tester.pump();
  }

  Future<void> toggleControls(WidgetTester tester) async {
    await tester.tapAt(tester.getCenter(find.byType(CustomScrollView)));
    await settle(tester, 3);
  }

  testWidgets('arrow keys, Page Up/Down and Space turn pages (Shift+Space back)', (tester) async {
    await open(tester);
    expect(offset(tester), 0);
    for (final key in [LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.arrowRight, LogicalKeyboardKey.pageDown, LogicalKeyboardKey.space]) {
      final before = offset(tester);
      await tester.sendKeyEvent(key);
      await settle(tester, 4);
      expect(offset(tester), greaterThan(before + 300), reason: '$key moves a page forward');
    }
    for (final key in [LogicalKeyboardKey.arrowUp, LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.pageUp]) {
      final before = offset(tester);
      await tester.sendKeyEvent(key);
      await settle(tester, 4);
      expect(offset(tester), lessThan(before - 300), reason: '$key moves a page back');
    }
    final before = offset(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await settle(tester, 4);
    expect(offset(tester), lessThan(before - 300), reason: 'Shift+Space goes back');
    await close(tester);
  });

  testWidgets('with the controls showing nothing turns pages; hiding them again brings it back', (tester) async {
    await open(tester);
    await toggleControls(tester); // controls on
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await settle(tester, 4);
    expect(offset(tester), 0, reason: 'not fully focused');
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.down(const Offset(100, 300), buttons: kForwardMouseButton));
    await tester.sendEventToBinding(mouse.up());
    await settle(tester, 4);
    expect(offset(tester), 0, reason: 'the mouse buttons wait too');

    await toggleControls(tester); // controls off
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await settle(tester, 4);
    expect(offset(tester), greaterThan(300));
    await close(tester);
  });

  testWidgets("the mouse's back and forward buttons turn pages", (tester) async {
    await open(tester);
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.down(const Offset(100, 300), buttons: kForwardMouseButton));
    await tester.sendEventToBinding(mouse.up());
    await settle(tester, 4);
    final forward = offset(tester);
    expect(forward, greaterThan(300));
    await tester.sendEventToBinding(mouse.down(const Offset(100, 300), buttons: kBackMouseButton));
    await tester.sendEventToBinding(mouse.up());
    await settle(tester, 4);
    expect(offset(tester), lessThan(forward - 300));
    await close(tester);
  });

  testWidgets('a mouse wheel notch turns one page (a spinning wheel one turn); with the controls showing it scrolls as usual', (tester) async {
    await open(tester);
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    final spot = tester.getCenter(find.byType(CustomScrollView));
    await tester.sendEventToBinding(mouse.hover(spot));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 120)));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 120))); // the same spin
    await settle(tester, 4);
    final page = offset(tester);
    expect(page, greaterThan(500), reason: 'about a screen, not 120 pixels');
    expect(page, lessThan(1000), reason: 'one page, not two');
    expect(find.byKey(const ValueKey('page-end-cover')), findsOneWidget, reason: 'it is a page turn');

    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300))); // a new notch, not the same spin
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, -120)));
    await settle(tester, 4);
    expect(offset(tester), lessThan(page - 300), reason: 'the other way back');

    await toggleControls(tester);
    final before = offset(tester);
    await tester.sendEventToBinding(mouse.hover(spot));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 120)));
    await settle(tester, 4);
    expect(offset(tester) - before, lessThan(300), reason: 'plain scrolling with the controls showing');
    await close(tester);
  });

  testWidgets('the wheel switch off: it scrolls', (tester) async {
    await open(tester, settings: const ReaderSettings(mouseWheel: false));
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(tester.getCenter(find.byType(CustomScrollView))));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 120)));
    await settle(tester, 4);
    expect(offset(tester), lessThan(300));
    expect(find.byKey(const ValueKey('page-end-cover')), findsNothing);
    await close(tester);
  });

  testWidgets('volume buttons: taken over only while fully focused; up goes back, down goes on', (tester) async {
    await open(tester);
    expect(volumeCalls, [true], reason: 'the activity is asked to hand over the buttons');
    Future<void> press(String key) async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          'yx_reader/volume_keys', const StandardMethodCodec().encodeMethodCall(MethodCall('key', key)), (_) {});
      await settle(tester, 4);
    }

    await press('down');
    final forward = offset(tester);
    expect(forward, greaterThan(300));
    await press('up');
    expect(offset(tester), lessThan(forward - 300));

    await toggleControls(tester);
    expect(volumeCalls.last, false, reason: 'with the controls showing the buttons are the phones again');
    final before = offset(tester);
    await press('down');
    expect(offset(tester), before, reason: 'and ignored here');
    await toggleControls(tester);
    expect(volumeCalls.last, true);
    await close(tester);
    expect(volumeCalls.last, false, reason: 'given back when the reader closes');
  });

  testWidgets('volume buttons switched off in the settings are never taken', (tester) async {
    await open(tester, settings: const ReaderSettings(volumeKeys: false));
    expect(volumeCalls, isEmpty);
    await close(tester);
  });

  test('the new switches are on by default and remembered', () {
    const d = ReaderSettings();
    expect((d.volumeKeys, d.mouseWheel), (true, true));
    final back = ReaderSettings.fromJson(d.copyWith(volumeKeys: false, mouseWheel: false).toJson());
    expect((back.volumeKeys, back.mouseWheel), (false, false));
  });
}
