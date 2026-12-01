// Android Auto: the library the car browses, and TTS started from it without a reader (a pick, or
// the system resuming the novel read last), which records its progress as reading does.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/reader/content.dart';
import 'package:yx_reader/reader/reading_position.dart';
import 'package:yx_reader/tts/car_library.dart';
import 'package:yx_reader/tts/media_controls.dart';
import 'package:yx_reader/tts/speech_engine.dart';
import 'package:yx_reader/tts/tts_controller.dart';
import 'package:yx_reader/tts/tts_settings.dart';

/// Says every sentence of the script at once, or holds after the first one ([hold]) until [gate].
class _Engine implements SpeechEngine {
  _Engine({this.hold = false});
  final bool hold;
  var gate = Completer<void>();
  final said = <String>[];
  final froms = <int>[];
  var _run = 0;

  @override
  Stream<TtsProgress> speak(SpeechScript script, {int from = 0}) async* {
    final run = ++_run;
    froms.add(from);
    for (var p = from; p < from + 200; p++) {
      final sentences = await script.paragraph(p);
      if (sentences == null || run != _run) return;
      for (var s = 0; s < sentences.length; s++) {
        said.add(sentences[s]);
        yield (paragraph: p, sentence: s, word: 0);
        if (hold) {
          await gate.future;
          if (run != _run) return;
        }
      }
    }
  }

  @override
  Future<void> stop() async {
    _run++;
    if (!gate.isCompleted) gate.complete();
    gate = Completer<void>();
  }

  @override
  Future<void> dispose() async {}
}

class _Controls implements MediaControls {
  final presses = StreamController<MediaControlEvent>.broadcast();
  LibraryChildren? library;
  LibraryEntry? resumption;

  @override
  Stream<MediaControlEvent> get events => presses.stream;
  @override
  Future<void> show({required String title, required String novel, String? artworkUri}) async {}
  @override
  Future<void> setPlaying(bool playing) async {}
  @override
  Future<void> hide() async {}
  @override
  Future<void> setLibrary(LibraryChildren children) async => library = children;
  @override
  Future<void> setResumption(LibraryEntry? entry) async => resumption = entry;

  void pick(String item, {bool resumed = false}) => presses.add((command: MediaCommand.playItem, interruption: false, item: item, resumed: resumed));
}

void main() {
  late AppServices services;
  late Directory dir;
  late String novelId;
  late _Controls controls;
  late _Engine engine;
  late TtsController tts;
  var ready = false; // a novel was set up (the id test sets none up)

  const first = '<p>One.</p><p>Two.</p><p>Three.</p>';

  Future<void> setUpNovel({int chapters = 3, bool continueChapters = false, bool hold = false}) async {
    dir = await Directory.systemTemp.createTemp('yx_reader_car');
    services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
    final lib = services.db.libraryDao;
    novelId = await lib.upsertNovel(const NovelInput(pluginId: 'test', path: '/n', name: 'N'));
    await lib.setInLibrary(novelId, true);
    await lib.replaceChapters(novelId, [for (var i = 0; i < chapters; i++) ChapterInput(path: '/c/$i', name: 'Chapter ${i + 1}', position: i)]);
    // Chapters 1 and 2 are on the device; the rest aren't (TTS stops before them).
    await services.novels.saveChapter(novelId, '/c/0', first, DownloadOrigin.manual);
    await services.novels.saveChapter(novelId, '/c/1', '<p>Second chapter begins.</p>', DownloadOrigin.manual);
    await services.db.settingsDao.setSetting(ttsSettingsKey, TtsSettings(continueChapters: continueChapters).toJson());
    engine = _Engine(hold: hold);
    controls = _Controls();
    tts = TtsController(services, (_) => engine, controls);
    ready = true;
  }

  tearDown(() async {
    if (!ready) return;
    ready = false;
    await tts.stop();
    await services.dispose();
    await dir.delete(recursive: true);
  });

  /// Waits (up to a few seconds) for [done].
  Future<void> until(bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(done(), isTrue);
  }

  Future<void> saveAt(String path, String html, String text) =>
      services.db.libraryDao.savePosition(novelId, path, anchorAt(cleanChapter(html), cleanChapter(html).normalizedText.indexOf(text)));

  test('the library is offered from the start, before anything plays', () async {
    await setUpNovel();
    expect(controls.library, isNotNull);
  });

  test('picking a novel in the car reads it from where it was left, with no reader, and it becomes what the car resumes', () async {
    await setUpNovel(hold: true);
    await saveAt('/c/0', first, 'Two.');
    controls.pick(CarItem.novelId(novelId));
    await until(() => engine.said.isNotEmpty);
    expect(engine.said.first, 'Two.');
    expect(tts.active, isTrue);
    expect(controls.resumption?.id, CarItem.novelId(novelId));
  });

  test('the car resuming the novel already being read carries on instead of starting over', () async {
    await setUpNovel(hold: true);
    controls.pick(CarItem.novelId(novelId));
    await until(() => engine.said.isNotEmpty);
    expect(engine.said.first, 'One.', reason: 'never opened: from the start');
    await tts.pause();
    controls.pick(CarItem.novelId(novelId), resumed: true);
    await until(() => !tts.paused);
    expect(engine.froms.length, 2, reason: 'resumed (one more run), not restarted from the saved spot');
    expect(engine.said.last, 'One.', reason: 'at the interrupted sentence');
  });

  test('a picked chapter starts at its saved spot, or at its top once it is read', () async {
    await setUpNovel(hold: true);
    await saveAt('/c/0', first, 'Three.');
    controls.pick(CarItem.chapterId(novelId, '/c/0'));
    await until(() => engine.said.isNotEmpty);
    expect(engine.said.last, 'Three.');
    await services.db.libraryDao.setRead(novelId, ['/c/0'], read: true);
    final before = engine.said.length;
    controls.pick(CarItem.chapterId(novelId, '/c/0'));
    await until(() => engine.said.length > before);
    expect(engine.said.last, 'One.');
  });

  test('reading on records progress: a chapter read to its end is marked read and the position follows the voice', () async {
    await setUpNovel(continueChapters: true);
    controls.pick(CarItem.chapterId(novelId, '/c/0'));
    await until(() => !tts.active && engine.said.contains('Second chapter begins.'));
    final lib = services.db.libraryDao;
    expect((await lib.stateOf(novelId, '/c/0'))?.read, isTrue, reason: 'finished and left for the next chapter');
    expect((await lib.stateOf(novelId, '/c/1'))?.read ?? false, isFalse, reason: 'reading ended in it, it was not left');
    expect(await lib.continueChapter(novelId), '/c/1', reason: 'Continue goes where the voice got to');
  });

  test('the library: Continue and Library tabs; recently read novels; a long chapter list in groups of 100', () async {
    await setUpNovel(chapters: 250);
    final library = CarLibrary(services);
    final root = await library.children(LibraryEntry.rootId);
    expect([for (final e in root) e.title], ['Continue', 'Library']);
    expect(await library.children(CarItem.continueId), isEmpty, reason: 'nothing read yet');
    await saveAt('/c/0', first, 'Two.');
    final recent = await library.children(CarItem.continueId);
    expect([for (final e in recent) (e.title, e.subtitle, e.playable)], [('N', 'Chapter 1', true)]);

    final novels = await library.children(CarItem.libraryId);
    expect([for (final e in novels) (e.browsable, e.playable)], [(true, false)], reason: 'a folder only: tapping it must open it, not play it');
    final inNovel = await library.children(novels.single.id);
    expect([for (final e in inNovel) e.title], ['Continue', 'Chapters 1–100', 'Chapters 101–200', 'Chapters 201–250']);
    expect((inNovel.first.id, inNovel.first.subtitle, inNovel.first.playable), (CarItem.novelId(novelId), 'Chapter 1', true), reason: 'Continue plays the novel');
    final groups = inNovel.skip(1).toList();
    expect(groups.every((g) => g.browsable && !g.playable), isTrue);
    final last = await library.children(groups.last.id);
    expect(last.length, 50);
    expect(last.first.id, CarItem.chapterId(novelId, '/c/200'));
    expect(last.first.title, 'Chapter 201');
  });

  test('entry ids survive any chapter path', () {
    const path = '/novel/a b%2F/chapter-1?x=1';
    final item = CarItem.parse(CarItem.chapterId('id/1', path));
    expect(item, isA<CarChapter>().having((c) => c.novel, 'novel', 'id/1').having((c) => c.path, 'path', path));
    expect(CarItem.parse('nonsense'), isNull);
  });
}
