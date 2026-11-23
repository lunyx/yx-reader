// Pressing Start TTS in the reader: the engine gets the chapter's paragraphs from the top of
// the screen, respelled, and runs on into saved chapters only when the setting allows.
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/reader/reader_screen.dart';
import 'package:yx_reader/tts/pronunciations.dart';
import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:yx_reader/tts/media_controls.dart';
import 'package:yx_reader/tts/speech_engine.dart';
import 'package:yx_reader/tts/tts_controller.dart';
import 'package:yx_reader/tts/tts_settings.dart';

/// Records what it was asked to say, reading the script (up to a limit). With [hold], it waits
/// after the first sentence until [gate] completes, so a test can look at the screen mid-speech.
class _FakeEngine implements SpeechEngine {
  _FakeEngine({this.hold = false, this.heldAtWord = 0, this.holdOn});
  final bool hold;

  /// Holds after saying this sentence (until [gate] completes), wherever it comes.
  final String? holdOn;

  /// The word the voice reports being on when it holds (an interruption mid-sentence).
  final int heldAtWord;
  var gate = Completer<void>();
  final said = <String>[];

  /// Where each run started (a jump starts a new one).
  final froms = <int>[];
  TtsSettings? settings;
  var _run = 0;

  @override
  Stream<TtsProgress> speak(SpeechScript script, {int from = 0}) async* {
    final run = ++_run;
    froms.add(from);
    var first = true;
    for (var p = from; p < from + 200; p++) {
      final sentences = await script.paragraph(p);
      if (sentences == null || run != _run) return;
      for (var s = 0; s < sentences.length; s++) {
        said.add(sentences[s]);
        yield (paragraph: p, sentence: s, word: 0);
        if (sentences[s] == holdOn) {
          await gate.future;
          if (run != _run) return;
        }
        if (hold && first) {
          first = false;
          if (heldAtWord > 0) yield (paragraph: p, sentence: s, word: heldAtWord);
          await gate.future; // held after each run's first sentence
          if (run != _run) return;
        }
      }
    }
  }

  @override
  Future<void> stop() async {
    _run++; // like the real engines: the current run ends
    if (!gate.isCompleted) gate.complete();
    gate = Completer<void>();
  }
  @override
  Future<void> dispose() async {}
}

/// Records what the media controls were told, and sends presses.
class _FakeControls implements MediaControls {
  final calls = <String>[];
  final presses = StreamController<MediaControlEvent>.broadcast();

  @override
  Stream<MediaControlEvent> get events => presses.stream;
  @override
  Future<void> show({required String title, required String novel, String? artworkUri}) async => calls.add('show $title / $novel');
  @override
  Future<void> setPlaying(bool playing) async => calls.add(playing ? 'playing' : 'paused');
  @override
  Future<void> hide() async => calls.add('hide');
  @override
  Future<void> setLibrary(LibraryChildren children) async => library = children;
  @override
  Future<void> setResumption(LibraryEntry? entry) async => resumption = entry;

  /// The library offered to media browsers, and what the system resumes.
  LibraryChildren? library;
  LibraryEntry? resumption;

  void press(MediaCommand command) => presses.add((command: command, interruption: false, item: null, resumed: false));

  /// A library entry picked in the car ([resumed]: the system resuming it).
  void pick(String item, {bool resumed = false}) => presses.add((command: MediaCommand.playItem, interruption: false, item: item, resumed: resumed));
}

void main() {
  late AppServices services;
  late _FakeControls controls;
  late Directory dir;
  late String novelId;

  Future<void> settle(WidgetTester tester, [int rounds = 10]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<_FakeEngine> start(WidgetTester tester,
      {required bool continueChapters, bool hold = false, int heldAtWord = 0, String? holdOn, String? firstChapter, double scrollBy = 0}) async {
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_reader_tts');
      services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      final lib = services.db.libraryDao;
      novelId = await lib.upsertNovel(const NovelInput(pluginId: 'test', path: '/n', name: 'N'));
      await lib.replaceChapters(novelId, [for (var i = 0; i < 3; i++) ChapterInput(path: '/c/$i', name: 'Chapter ${i + 1}', position: i)]);
      // Chapters 1 and 2 are saved; chapter 3 isn't (TTS must not fetch it).
      await services.novels.saveChapter(novelId, '/c/0', firstChapter ?? '<p>Li Qi Ye woke.</p><p>The qi was calm.</p>', DownloadOrigin.manual);
      await services.novels.saveChapter(novelId, '/c/1', '<p>Second chapter begins.</p>', DownloadOrigin.manual);
      await services.db.settingsDao.setSetting(ttsSettingsKey, TtsSettings(continueChapters: continueChapters).toJson());
      await services.db.settingsDao.setSetting(globalPronunciationsKey, Pronunciations.toJson([(written: 'qi', sayAs: 'chee')]));
      await services.db.settingsDao.setNovelSetting(novelId, novelPronunciationsKey, Pronunciations.toJson([(written: 'Li Qi Ye', sayAs: 'Lee Chee Yeh')]));
    });
    final engine = _FakeEngine(hold: hold, heldAtWord: heldAtWord, holdOn: holdOn);
    controls = _FakeControls();
    tester.view.physicalSize = const Size(1080, 2000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        servicesProvider.overrideWithValue(services),
        speechEngineFactoryProvider.overrideWithValue((s) => engine..settings = s),
        mediaControlsProvider.overrideWithValue(controls),
      ],
      child: MaterialApp(home: ReaderScreen(novelId: novelId, chapterPath: '/c/0')),
    ));
    await settle(tester, 20);
    if (scrollBy > 0) {
      await tester.drag(find.byType(CustomScrollView), Offset(0, -scrollBy));
      await settle(tester, 6);
    }
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    await tester.tapAt(Offset(screen.width / 2, screen.height / 2)); // show the controls
    await settle(tester, 3);
    await tester.tap(find.byTooltip('Start TTS'));
    await settle(tester, 10);
    return engine;
  }

  Future<void> finish(WidgetTester tester) async {
    // TTS outlives the reader: stop it before the app's services go.
    final reader = find.byType(ReaderScreen);
    if (reader.evaluate().isNotEmpty) await tester.runAsync(ProviderScope.containerOf(tester.element(reader)).read(ttsControllerProvider).stop);
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 5);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
  }

  testWidgets('Start TTS speaks the chapter respelled, then runs on into the saved chapter and stops before the unsaved one', (tester) async {
    final engine = await start(tester, continueChapters: true);
    expect(engine.settings, isNotNull, reason: 'pressing Start TTS built an engine from the settings');
    expect(engine.said, contains('Lee Chee Yeh woke.'), reason: "the novel's pronunciation applied");
    expect(engine.said, contains('The chee was calm.'), reason: 'the global pronunciation applied');
    expect(engine.said, contains('Second chapter begins.'), reason: 'ran on into the saved next chapter');
    expect(engine.said.where((p) => p.contains('Chapter 3')), isEmpty, reason: 'never the unsaved chapter');
    await finish(tester);
  });

  testWidgets('while speaking: the sentence is highlighted with the accent and the controls hide themselves', (tester) async {
    final engine = await start(tester, continueChapters: true, hold: true);
    expect(engine.said, ['Lee Chee Yeh woke.'], reason: 'held after the first sentence');
    expect(find.byTooltip('Stop TTS').hitTestable(), findsNothing, reason: 'the controls hid once speech started');
    // The spoken sentence has a background; the next one doesn't.
    TextSpan? spanWith(String text) {
      for (final p in tester.renderObjectList<RenderParagraph>(find.byType(RichText))) {
        TextSpan? found;
        p.text.visitChildren((span) {
          if (span is TextSpan && (span.text ?? '').contains(text)) found = span;
          return found == null;
        });
        if (found != null) return found;
      }
      return null;
    }

    expect(spanWith('Li Qi Ye woke.')?.style?.backgroundColor, isNotNull, reason: 'the spoken sentence is highlighted (as displayed, not respelled)');
    expect(spanWith('The qi was calm.')?.style?.backgroundColor, isNull);
    engine.gate.complete();
    await settle(tester, 10);
    expect(spanWith('Li Qi Ye woke.')?.style?.backgroundColor, isNull, reason: 'the highlight goes when TTS ends');
    await finish(tester);
  });

  testWidgets('pausing and resuming continues at the start of the interrupted word, in the displayed text', (tester) async {
    final engine = await start(tester, continueChapters: false, hold: true, heldAtWord: 3, firstChapter: '<p>Li Qi Ye woke up early today.</p><p>Next.</p>');
    expect(engine.said, ['Lee Chee Yeh woke up early today.']);
    final tts = ProviderScope.containerOf(tester.element(find.byType(ReaderScreen))).read(ttsControllerProvider);
    await tester.runAsync(tts.pause);
    await settle(tester, 3);
    expect(tts.paused, isTrue);
    expect(tts.active, isTrue, reason: 'paused, not stopped');
    await tester.runAsync(tts.resume);
    await settle(tester, 5);
    expect(engine.said.last, 'woke up early today.', reason: 'word 3 of the respelled sentence is "woke" in the displayed one');
    // The reading keeps its paragraphs after resuming: previous goes back to the paragraph's start,
    // not to the word reading resumed at.
    controls.press(MediaCommand.previous);
    await settle(tester, 3);
    expect(engine.said.last, 'Lee Chee Yeh woke up early today.');
    engine.gate.complete();
    await settle(tester, 10);
    await finish(tester);
  });

  testWidgets('media controls: shown with the chapter and novel; pause, play, next and stop work', (tester) async {
    final engine = await start(tester, continueChapters: false, hold: true, firstChapter: '<p>One.</p><p>Two.</p><p>Three.</p>');
    expect(controls.calls, ['show Chapter 1 / N', 'playing']);
    final tts = ProviderScope.containerOf(tester.element(find.byType(ReaderScreen))).read(ttsControllerProvider);
    controls.press(MediaCommand.pause);
    await settle(tester, 3);
    expect(tts.paused, isTrue);
    expect(controls.calls.last, 'paused');
    controls.press(MediaCommand.play);
    await settle(tester, 3);
    expect(tts.paused, isFalse);
    expect(controls.calls.last, 'playing');
    final runs = engine.froms.length;
    controls.press(MediaCommand.next);
    await settle(tester, 3);
    expect(engine.froms.length, runs + 1, reason: 'next starts reading again');
    expect(engine.said.last, 'Two.', reason: 'one paragraph on');
    controls.press(MediaCommand.stop);
    await settle(tester, 3);
    expect(tts.active, isFalse);
    expect(controls.calls.last, 'hide');
    await finish(tester);
  });

  test('a cover is given to the system only when it can load it', () {
    expect(systemArtwork('https://example.com/c.jpg'), 'https://example.com/c.jpg');
    expect(systemArtwork('/data/covers/c.jpg'), '/data/covers/c.jpg');
    expect(systemArtwork(r'C:\covers\c.jpg'), r'C:\covers\c.jpg');
    expect(systemArtwork('covers/c.jpg'), isNull);
    expect(systemArtwork(null), isNull);
  });

  testWidgets('while TTS reads, the volume buttons stay volume buttons; after it stops they turn pages again', (tester) async {
    final taken = <bool>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('yx_reader/volume_keys'), (call) async {
      if (call.method == 'setActive') taken.add(call.arguments as bool);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('yx_reader/volume_keys'), null));
    final engine = await start(tester, continueChapters: false, hold: true);
    expect(find.byTooltip('Stop TTS').hitTestable(), findsNothing, reason: 'controls hidden: the reader is focused');
    expect(taken.lastOrNull, isNot(true), reason: 'not taken while TTS reads');
    final tts = ProviderScope.containerOf(tester.element(find.byType(ReaderScreen))).read(ttsControllerProvider);
    await tester.runAsync(tts.stop);
    await settle(tester, 5);
    expect(taken.last, isTrue, reason: 'page turns again once TTS is off');
    engine.gate.complete();
    await finish(tester);
  });

  testWidgets('leaving the reader, TTS keeps reading; the media controls stop it', (tester) async {
    final engine = await start(tester, continueChapters: true, hold: true);
    final tts = ProviderScope.containerOf(tester.element(find.byType(ReaderScreen))).read(ttsControllerProvider);
    // The reader closes: the same app (providers and all) with another screen.
    await tester.pumpWidget(ProviderScope(
      overrides: [
        servicesProvider.overrideWithValue(services),
        speechEngineFactoryProvider.overrideWithValue((s) => engine..settings = s),
        mediaControlsProvider.overrideWithValue(controls),
      ],
      child: const MaterialApp(home: SizedBox()),
    ));
    await settle(tester, 30); // well past the 2 s after which leaving used to stop it
    expect(tts.active, isTrue, reason: 'still reading with no reader open');
    engine.gate.complete();
    await settle(tester, 10);
    expect(engine.said, contains('Second chapter begins.'), reason: 'ran on into the next chapter without a screen');
    controls.press(MediaCommand.stop);
    await settle(tester, 3);
    expect(tts.active, isFalse);
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 5);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
  });

  testWidgets('Continue while TTS reads a later chapter opens the reader at its sentence and leaves TTS alone', (tester) async {
    final engine = await start(tester, continueChapters: true, holdOn: 'Second chapter begins.');
    final tts = ProviderScope.containerOf(tester.element(find.byType(ReaderScreen))).read(ttsControllerProvider);
    expect(tts.spot?.chapter, 1, reason: 'TTS is in the second chapter');
    Widget app(Widget home) => ProviderScope(
          overrides: [
            servicesProvider.overrideWithValue(services),
            speechEngineFactoryProvider.overrideWithValue((s) => engine..settings = s),
            mediaControlsProvider.overrideWithValue(controls),
          ],
          child: MaterialApp(home: home),
        );
    // Leave the reader, then come back with Continue, which points at the first chapter.
    await tester.pumpWidget(app(const SizedBox()));
    await settle(tester, 5);
    final runs = engine.froms.length;
    await tester.pumpWidget(app(ReaderScreen(novelId: novelId, chapterPath: '/c/0', atTts: true)));
    await settle(tester, 20);
    expect(engine.froms.length, runs, reason: 'TTS was not moved back to the page');
    expect(find.textContaining('Second chapter begins.', findRichText: true).hitTestable(), findsOneWidget, reason: 'opened where TTS reads');
    engine.gate.complete();
    await finish(tester);
  });

  testWidgets('scrolling by hand moves reading to the new top a moment after it stops, and TTS stays on', (tester) async {
    String sentence(int i) => 'Paragraph $i of the long chapter, with enough words to fill a line or two, ending $i.';
    final long = [for (var i = 0; i < 80; i++) '<p>${sentence(i)}</p>'].join();
    final engine = await start(tester, continueChapters: false, hold: true, firstChapter: '<p>Li Qi Ye woke.</p>$long');
    expect(engine.froms, [0], reason: 'started');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await settle(tester, 6); // under a second: still waiting for the scrolling to stop
    expect(engine.froms, [0]);
    await settle(tester, 12); // over a second
    expect(engine.froms.length, 2, reason: 'reading moved once');
    expect(tester.takeException(), isNull);
    // It starts at the first word on screen, so possibly mid-sentence: find which paragraph that is.
    final n = [for (var i = 0; i < 80; i++) i]
        .firstWhere((i) => sentence(i).endsWith(engine.said.last), orElse: () => -1);
    expect(n, greaterThan(1), reason: 'it carries on from where the screen now starts, further down (said: "${engine.said.last}")');
    engine.gate.complete();
    await settle(tester, 5);
    await finish(tester);
  });

  // Every position within a line (lines are about 29 px here): a line cut at the top never counts.
  for (var by = 301.0; by <= 331; by += 3) {
  testWidgets('TTS starts at the first word on screen, not at the start of a paragraph cut off above (scrolled ${by.round()} px)', (tester) async {
    final words = [for (var i = 0; i < 400; i++) 'w$i'].join(' ');
    final engine = await start(tester, continueChapters: false, hold: true, firstChapter: '<p>$words.</p>', scrollBy: by);
    final first = engine.said.first;
    expect(first, isNot(startsWith('w0 ')), reason: 'not from the paragraph start, which is above the screen');
    expect(RegExp(r'^w\d+ ').hasMatch(first), isTrue, reason: 'from a word, mid-sentence');
    // That word is wholly on screen: a line cut at the top edge doesn't count as on screen.
    final word = first.split(' ').first;
    final vp = tester.getRect(find.byType(CustomScrollView));
    final para = tester.renderObjectList<RenderParagraph>(find.byType(RichText)).firstWhere((p) => p.text.toPlainText().startsWith('w0 '));
    final at = para.text.toPlainText().indexOf('$word ');
    final box = para.getBoxesForSelection(TextSelection(baseOffset: at, extentOffset: at + word.length)).first;
    final top = para.localToGlobal(Offset(0, box.top)).dy;
    expect(top, greaterThanOrEqualTo(vp.top - 0.5), reason: 'the first word spoken starts on a line wholly on screen');
    // And it's the first such line: the line above it is cut by (or above) the top edge.
    // The line above it (the nearest line top above this one) is cut by the top edge: no whole line was skipped.
    final lineTops = {
      for (final b in para.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: para.text.toPlainText().length))) para.localToGlobal(Offset(0, b.top)).dy,
    };
    final above = lineTops.where((t) => t < top - 1).reduce((a, b) => a > b ? a : b);
    expect(above, lessThan(vp.top - 0.5), reason: 'the line above is cut by the top edge: no whole line was skipped');
    engine.gate.complete();
    await settle(tester, 5);
    await finish(tester);
  });
  }

  testWidgets('scrolling within one long paragraph moves reading too, to the first whole line', (tester) async {
    final sentences = [for (var i = 0; i < 150; i++) 'Sentence s$i is here.'].join(' ');
    final engine = await start(tester, continueChapters: false, hold: true, firstChapter: '<p>$sentences</p>');
    expect(engine.said.first, startsWith('Sentence s0 '));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -407));
    await settle(tester, 18); // over a second after the scrolling stops
    expect(engine.froms.length, 2, reason: 'reading moved although it is the same paragraph');
    final said = engine.said.last;
    final m = RegExp(r's(\d+)').firstMatch(said);
    expect(m, isNotNull, reason: 'said: "$said"');
    expect(int.parse(m!.group(1)!), greaterThan(3), reason: 'further down the paragraph (said: "$said")');
    // The first word said is wholly on screen.
    final word = said.split(' ').first;
    final vp = tester.getRect(find.byType(CustomScrollView));
    final para = tester.renderObjectList<RenderParagraph>(find.byType(RichText)).firstWhere((p) => p.text.toPlainText().startsWith('Sentence s0 '));
    final text = para.text.toPlainText();
    final at = text.indexOf(word == 'Sentence' ? 'Sentence ${m.group(0)} ' : '$word ');
    final box = para.getBoxesForSelection(TextSelection(baseOffset: at, extentOffset: at + 1)).first;
    expect(para.localToGlobal(Offset(0, box.top)).dy, greaterThanOrEqualTo(vp.top - 0.5), reason: 'starts on a whole line (said: "$said")');
    engine.gate.complete();
    await settle(tester, 5);
    await finish(tester);
  });

  testWidgets('after a fling, reading moves once the glide stops, and the page then stays put', (tester) async {
    final sentences = [for (var i = 0; i < 2000; i++) 'Sentence s$i is here.'].join(' ');
    final engine = await start(tester, continueChapters: false, hold: true, firstChapter: '<p>$sentences</p>');
    double offset() => tester.state<ScrollableState>(find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first).position.pixels;
    await tester.fling(find.byType(CustomScrollView), const Offset(0, -500), 12000);
    // Through the glide and after it, the page only moves on (nothing pulls it back to where reading was).
    var last = offset();
    for (var i = 0; i < 50; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(offset(), greaterThanOrEqualTo(last - 0.5), reason: 'pulled back ${(last - offset()).round()} px at ${(i + 1) * 100} ms');
      last = offset();
    }
    expect(engine.froms.length, 2, reason: 'reading moved once');
    final after = offset();
    // The first word said is wholly on screen where the page came to rest.
    final said = engine.said.last;
    final m = RegExp(r's(\d+)').firstMatch(said)!;
    final vp = tester.getRect(find.byType(CustomScrollView));
    final para = tester.renderObjectList<RenderParagraph>(find.byType(RichText)).firstWhere((p) => p.text.toPlainText().startsWith('Sentence s0 '));
    final text = para.text.toPlainText();
    final first = said.split(' ').first;
    final at = first == 'Sentence' ? text.indexOf('Sentence ${m.group(0)} ') : text.indexOf('${m.group(0)} ');
    final box = para.getBoxesForSelection(TextSelection(baseOffset: at, extentOffset: at + 1)).first;
    final top = para.localToGlobal(Offset(0, box.top)).dy;
    expect(top, inInclusiveRange(vp.top - 0.5, vp.bottom), reason: 'it starts on screen where the glide ended (said: "$said")');
    // The next sentence comes (it's on the same line or the next): the page stays where it came to rest.
    engine.gate.complete();
    await settle(tester, 10);
    expect(offset(), after, reason: 'no automatic scroll after the jump');
    await finish(tester);
  });

  testWidgets('with "Continue into the next chapter" off, only the current chapter is spoken', (tester) async {
    final engine = await start(tester, continueChapters: false);
    expect(engine.said, contains('Lee Chee Yeh woke.'));
    expect(engine.said, isNot(contains('Second chapter begins.')));
    await finish(tester);
  });
}
