import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:storage/storage.dart';

import '../core/app_log.dart';
import '../core/services.dart';
import '../reader/content.dart';
import '../reader/reading_position.dart';
import '../reader/reading_session.dart';
import '../settings/app_settings.dart';
import 'car_library.dart';
import 'media_controls.dart';
import 'pronunciations.dart';
import 'speech_engine.dart';
import 'spoken_text.dart';
import 'tts_settings.dart';

/// What is being spoken: a sentence of a block, as a range of the block's displayed text.
typedef TtsSpot = ({int chapter, int block, int start, int end});

/// What TTS reads for a novel: from a spot in a chapter (the first word on screen), then the following
/// chapters (in the same column: a section's end stops it) that are already on the device, either
/// loaded by the reader or saved. It stops at the first chapter that isn't, so TTS never fetches
/// a chapter's text. Later chapters are only looked at when the engine gets to them.
class NovelTtsScript implements SpeechScript {
  NovelTtsScript({
    required this.session,
    required this.continueChapters,
    required this.hideNotes,
    required this.pronunciations,
    required int chapter,
    this.block = 0,
    this.inBlock = 0,
  }) : _first = chapter;

  /// Where in the first chapter reading starts: the block, and the offset in its displayed text.
  final int block, inBlock;

  /// The novel's chapters as they are loaded for reading. TTS reads what the session has
  /// loaded; the session loads ahead as playback reaches each chapter.
  final ReadingSession session;

  AppServices get services => session.services;
  NovelRow get novel => session.novel;
  List<ChapterWithState> get chapters => session.chapters;

  /// Run on into the following chapters (the TTS setting); otherwise one chapter only.
  final bool continueChapters;
  final bool hideNotes;

  /// Respellings applied to what is said.
  final Pronunciations pronunciations;


  /// The content of each chapter reached (to find a word again in its displayed text).
  final _contents = <int, ChapterContent>{};
  final int _first;
  final _segments = <({int chapter, List<TtsParagraph> paragraphs})>[];
  var _ended = false;
  Future<void>? _adding;

  int get _total => _segments.fold(0, (n, s) => n + s.paragraphs.length);

  @override
  Future<List<String>?> paragraph(int index) async => (await _at(index))?.paragraph.sentences.map((s) => s.text).toList();

  /// Where paragraph [index] is (loading chapters up to it), or null past the end.
  Future<({int chapter, TtsParagraph paragraph})?> _at(int index) async {
    while (index >= _total && !_ended) {
      await (_adding ??= _addNext().whenComplete(() => _adding = null));
    }
    return at(index);
  }

  /// Where paragraph [index] is, if its chapter has been reached.
  ({int chapter, TtsParagraph paragraph})? at(int index) {
    var i = index;
    for (final s in _segments) {
      if (i < s.paragraphs.length) return (chapter: s.chapter, paragraph: s.paragraphs[i]);
      i -= s.paragraphs.length;
    }
    return null;
  }

  /// The chapter reading starts in.
  int get startChapter => _first;

  /// The paragraph to start at for [chapter], [block] (the first at or after that block), loading
  /// chapters up to it; null when that chapter isn't part of this script.
  Future<int?> indexOf(int chapter, int block) async {
    var base = 0;
    for (var s = 0;; s++) {
      while (s >= _segments.length && !_ended) {
        await (_adding ??= _addNext().whenComplete(() => _adding = null));
      }
      if (s >= _segments.length) return null;
      final seg = _segments[s];
      if (seg.chapter == chapter) {
        final i = seg.paragraphs.indexWhere((p) => p.block >= block);
        return base + (i < 0 ? seg.paragraphs.length - 1 : i);
      }
      if (seg.chapter > chapter) return null;
      base += seg.paragraphs.length;
    }
  }

  /// What is said of paragraph [index] when continuing at word [word] of its sentence [sentence]
  /// (where it was interrupted): its sentences from that word's start, or from the sentence's
  /// start (see [wordStart]); [word] is the word they start at (0 for the sentence's start).
  /// Null if that paragraph hasn't been reached.
  ({List<String> sentences, int word})? resumedSentences(int index, int sentence, int word) {
    final where = at(index);
    final content = where == null ? null : _contents[where.chapter];
    if (where == null || content == null || sentence >= where.paragraph.sentences.length) return null;
    final block = content.blocks[where.paragraph.block];
    if (block is! TextBlock) return null;
    final s = where.paragraph.sentences[sentence];
    final from = wordStart(block.text, s, word);
    return (
      sentences: [for (final said in spokenSentences(block, pronunciations: pronunciations, from: from)) said.text],
      word: from == s.start ? 0 : word,
    );
  }


  Future<void> _addNext() async {
    final next = _segments.isEmpty ? _first : (continueChapters ? session.neighbour(_segments.last.chapter, 1) : -1);
    if (next < 0) {
      _ended = true;
      return;
    }
    // TTS reads ahead of playback, so the next chapter may still be loading: the session loads it
    // as playback reaches the chapter before.
    final content = (await session.whenLoaded(next)).content;
    if (content == null) {
      _ended = true;
      services.log.debug(LogSource.reader, 'TTS: stops before ${chapters[next].chapter.path}: it could not be loaded');
      return;
    }
    _contents[next] = content;
    final first = _segments.isEmpty;
    _segments.add((
      chapter: next,
      paragraphs: paragraphsFrom(content,
          fromBlock: first ? block : 0, fromOffset: first ? inBlock : 0, skip: hideNotes ? content.hideable : const {}, pronunciations: pronunciations),
    ));
  }
}

/// A script as the voice reads it after a pause: paragraph [index] from the interrupted word on
/// ([first]), then [base]'s following paragraphs. Progress through it is turned back into
/// [base]'s terms, so the reading keeps its paragraphs (previous, next, highlighting).
class _ResumedScript implements SpeechScript {
  _ResumedScript(this.base, this.at, this.first);
  final SpeechScript base;

  /// Where in [base] it starts (paragraph, sentence, and the word [first] starts at).
  final TtsProgress at;
  final List<String> first;

  @override
  Future<List<String>?> paragraph(int index) => index == 0 ? Future.value(first) : base.paragraph(at.paragraph + index);

  /// [p], a position in this view, as a position in [base].
  TtsProgress inBase(TtsProgress p) => p.paragraph > 0
      ? (paragraph: at.paragraph + p.paragraph, sentence: p.sentence, word: p.word)
      : (paragraph: at.paragraph, sentence: at.sentence + p.sentence, word: p.sentence == 0 ? at.word + p.word : p.word);
}

/// TTS for the whole app: one engine, one novel at a time. It lives outside the reader screen,
/// so reading carries on when the reader is rebuilt (a chapter jump replaces it) or closed: it
/// stops when asked to (the reader's button, the media controls) or at the end of what can be
/// loaded. A reader showing the novel shows what is being spoken ([spot]) and moves it ([jumpTo]);
/// the reading session keeps loading ahead as playback moves, with or without one.
///
/// It also starts reading without a reader ([playNovel]): a pick in Android Auto's library
/// ([CarLibrary], offered from startup), or the system resuming the novel read last. As it reads it
/// saves where it is and marks the chapters it finishes read, as reading them would.
class TtsController extends ChangeNotifier {
  TtsController(this._services, this._buildEngine, this._controls) {
    _commands = _controls.events.listen(_onCommand);
    unawaited(_controls.setLibrary(CarLibrary(_services).children));
  }

  final AppServices _services;
  final SpeechEngine Function(TtsSettings) _buildEngine;

  /// The system's media controls, shown while TTS is on.
  final MediaControls _controls;
  late final StreamSubscription<MediaControlEvent> _commands;

  /// The chapter the media controls show.
  int? _shownChapter;

  SpeechEngine? _engine;
  NovelTtsScript? _script;
  var _run = 0;

  /// The novel being read, while TTS is on.
  String? get novelId => _engine == null ? null : _script?.novel.id;

  /// The reading session of the novel being read, while TTS is on (a reader opening that novel
  /// shares it).
  ReadingSession? get session => _engine == null ? null : _script?.session;
  bool get active => _engine != null;

  /// The sentence being spoken; null until speech starts.
  TtsSpot? spot;

  /// The chapter being read while TTS is on: the spoken sentence's, or where reading starts.
  int? get chapter => _engine == null ? null : spot?.chapter ?? _script?.startChapter;

  /// Where the voice is in the current script, to the word (for [resume]).
  TtsProgress? _heard;

  /// Reading is paused: TTS stays on, and [resume] continues at the interrupted word.
  bool get paused => _paused;
  var _paused = false;

  /// Starts reading [script] at paragraph [from] (stopping anything already being read).
  Future<void> start(NovelTtsScript script, TtsSettings settings, {required int from}) async {
    await _stopReading();
    final previous = _script;
    _script = script;
    script.session.retain(); // before letting go of the previous one: a jump keeps the same session
    previous?.session.release();
    _engine = _buildEngine(settings);
    spot = null;
    _heard = null;
    notifyListeners();
    _showChapter(script.startChapter);
    unawaited(_controls.setPlaying(true));
    // What Android Auto (or a Bluetooth play) resumes later: this novel, where it was saved.
    unawaited(_controls.setResumption(CarLibrary.resumption(script.novel)));
    _speak(from);
  }

  /// Starts reading [novelId] without a reader (a pick in Android Auto, the system resuming it):
  /// at [chapterPath] from its saved spot (from its start once it's read, as the chapter list
  /// opens it), or else where Continue opens the novel. Already reading the novel, a request for
  /// the novel itself carries on (resuming if paused) rather than starting over: Android Auto
  /// sends it again when it reconnects.
  Future<void> playNovel(String novelId, {String? chapterPath}) async {
    if (active && this.novelId == novelId && chapterPath == null) {
      if (_paused) await resume();
      return;
    }
    final services = _services, lib = services.db.libraryDao;
    final reading = session;
    final s = reading != null && reading.novel.id == novelId ? reading : await ReadingSession.open(services, novelId);
    if (s == null || s.chapters.isEmpty) {
      services.log.warn(LogSource.reader, 'TTS: nothing to read in novel $novelId');
      return;
    }
    s.retain(); // while getting ready
    try {
      final path = chapterPath ?? await lib.continueChapter(novelId);
      var index = path == null ? -1 : s.chapters.indexWhere((c) => c.chapter.path == path);
      // Never opened: the first unread chapter, as the novel's Start reading button.
      if (index < 0) index = math.max(0, s.chapters.indexWhere((c) => !c.read));
      final chapter = s.chapters[index];
      unawaited(s.loadAround(index));
      final content = (await s.whenLoaded(index)).content;
      if (content == null) {
        services.log.warn(LogSource.reader, 'TTS: ${chapter.chapter.path} could not be loaded; not starting');
        return;
      }
      final state = await lib.stateOf(novelId, chapter.chapter.path);
      // As saved now (the session's list can be older than a read mark).
      final anchor = state == null || (chapterPath != null && state.read) ? null : TextAnchor.fromRow(state);
      final (block, inBlock) = anchor == null ? (0, 0) : content.locate(resolveAnchor(content, anchor));
      final tts = await loadTtsSettings(services);
      final reader = ReaderSettings.fromJson(await services.db.settingsDao.getSetting(readerSettingsKey));
      final script = NovelTtsScript(
        session: s,
        continueChapters: tts.continueChapters,
        hideNotes: reader.hideNotes,
        pronunciations: await loadPronunciations(services, novelId),
        chapter: index,
        block: block,
        inBlock: inBlock,
      );
      services.log.info(LogSource.reader, 'TTS: from ${chapter.chapter.path}, block $block at $inBlock (no reader)');
      await start(script, tts, from: 0);
    } finally {
      s.release();
    }
  }

  /// A library entry picked, or resumed by the system (see [CarLibrary]).
  void _onPick(String? item) {
    switch (item == null ? null : CarItem.parse(item)) {
      case CarNovel(:final novel):
        unawaited(playNovel(novel));
      case CarChapter(:final novel, :final path):
        unawaited(playNovel(novel, chapterPath: path));
      default:
        _services.log.warn(LogSource.reader, 'TTS: no such library entry: $item');
    }
  }

  /// When the position was last saved; it follows the voice every [_saveEvery] at most.
  var _savedAt = DateTime(0);
  static const _saveEvery = Duration(seconds: 5);

  /// Reading moved from [before] to [now] (sentences; [before] null at a start or a jump): a
  /// chapter read to its end and left for the next is marked read, and the position is saved now
  /// and then, as reading on screen does.
  void _record(TtsSpot? before, TtsSpot now) {
    final script = _script;
    if (script == null) return;
    final finished = before != null && now.chapter > before.chapter;
    if (finished) {
      unawaited(_services.db.libraryDao
          .setRead(script.novel.id, [script.chapters[before.chapter].chapter.path], read: true)
          .catchError((Object e) => _services.log.warn(LogSource.reader, 'TTS: marking read failed: $e')));
    }
    if (before == null || finished || DateTime.now().difference(_savedAt) >= _saveEvery) _savePosition(now);
  }

  /// Saves [at] as where the novel is read to (forward only: Continue goes to the furthest point).
  void _savePosition(TtsSpot? at) {
    final script = _script;
    final content = at == null ? null : script?.session.loaded[at.chapter]?.content;
    if (script == null || at == null || content == null || at.block >= content.starts.length) return;
    _savedAt = DateTime.now();
    unawaited(_services.db.libraryDao
        .savePosition(script.novel.id, script.chapters[at.chapter].chapter.path, anchorAt(content, content.starts[at.block] + at.start), forwardOnly: true)
        .catchError((Object e) => _services.log.warn(LogSource.reader, 'TTS: saving the position failed: $e')));
  }

  /// Shows [chapter] of the novel being read in the media controls.
  void _showChapter(int chapter) {
    final script = _script;
    if (script == null || chapter == _shownChapter || chapter >= script.chapters.length) return;
    // Playback is in this chapter now: load around it, as reading it on screen would.
    unawaited(script.session.loadAround(chapter));
    _shownChapter = chapter;
    final novel = script.novel;
    unawaited(_controls.show(title: script.chapters[chapter].chapter.name, novel: novel.name, artworkUri: systemArtwork(novel.customCover ?? novel.cover)));
  }

  void _onCommand(MediaControlEvent e) {
    if (e.command == MediaCommand.playItem) return _onPick(e.item);
    if (_engine == null) return;
    switch (e.command) {
      case MediaCommand.play:
        unawaited(resume());
      case MediaCommand.pause:
        unawaited(pause());
      case MediaCommand.next:
        unawaited(skip(1));
      case MediaCommand.previous:
        unawaited(skip(-1));
      case MediaCommand.stop:
        unawaited(stop());
      case MediaCommand.playItem:
        break; // above
    }
  }

  /// Moves reading [delta] paragraphs on or back (the media controls' next and previous). While
  /// paused, it moves where [resume] continues.
  Future<void> skip(int delta) async {
    final engine = _engine;
    if (engine == null) return;
    final from = math.max(0, (_heard?.paragraph ?? 0) + delta);
    _heard = (paragraph: from, sentence: 0, word: 0);
    if (_paused) return;
    _run++; // retire the reading loop, as for a jump
    await engine.stop();
    if (_engine == engine) _speak(from);
  }

  /// Reads the script from paragraph [from], or [resumed]: a view of it continuing mid-paragraph.
  void _speak(int from, {_ResumedScript? resumed}) {
    final run = ++_run;
    final engine = _engine!, script = _script!;
    () async {
      try {
        await for (final heard in engine.speak(resumed ?? script, from: resumed == null ? from : 0)) {
          if (run != _run) return;
          final p = resumed == null ? heard : resumed.inBase(heard);
          final where = script.at(p.paragraph);
          if (where == null || p.sentence >= where.paragraph.sentences.length) continue;
          _heard = p;
          final s = where.paragraph.sentences[p.sentence];
          final next = (chapter: where.chapter, block: where.paragraph.block, start: s.start, end: s.end);
          if (next != spot) {
            // Words come several times a second; listeners only care about the sentence.
            _record(spot, next);
            spot = next;
            notifyListeners();
            _showChapter(where.chapter);
          }
        }
      } on Object catch (e, st) {
        _services.log.error(LogSource.reader, 'TTS failed', error: e, stack: st);
      }
      if (run == _run) await stop(); // the end of what there is to read
    }();
  }

  /// Moves reading to where [script] starts (the reader was navigated: the first word on screen
  /// now), with the same settings. Returns whether TTS is still on.
  Future<bool> jumpTo(NovelTtsScript script) async {
    final engine = _engine;
    if (engine == null) return false;
    // Retire the current reading loop first: stopping the engine ends it, and a loop that ends
    // on its own means "nothing left to read", which would turn TTS off.
    _run++;
    // The same engine goes on: the audio it kept (played a moment ago, or fetched ahead) can be
    // played again where the new reading says the same.
    await engine.stop();
    if (_engine != engine) return false; // stopped meanwhile
    final previous = _script;
    _script = script;
    script.session.retain();
    previous?.session.release();
    spot = null;
    _heard = null;
    _paused = false;
    notifyListeners();
    _showChapter(script.startChapter);
    unawaited(_controls.setPlaying(true));
    _speak(0);
    return true;
  }

  /// Pauses reading (an interruption, the pause button). TTS stays on; [resume] continues.
  Future<void> pause() async {
    final engine = _engine;
    if (engine == null || _paused) return;
    _paused = true;
    _run++; // retire the reading loop: its end means paused here, not "nothing left to read"
    _savePosition(spot);
    notifyListeners();
    unawaited(_controls.setPlaying(false));
    await engine.stop();
  }

  /// Continues after [pause], at the start of the word that was being said.
  Future<void> resume() async {
    final script = _script, heard = _heard;
    if (_engine == null || !_paused || script == null) return;
    _paused = false;
    notifyListeners();
    unawaited(_controls.setPlaying(true));
    final rest = heard == null ? null : script.resumedSentences(heard.paragraph, heard.sentence, heard.word);
    if (heard == null || rest == null) {
      _speak(heard?.paragraph ?? 0);
      return;
    }
    _speak(heard.paragraph, resumed: _ResumedScript(script, (paragraph: heard.paragraph, sentence: heard.sentence, word: rest.word), rest.sentences));
  }

  /// Turns TTS off, and the media controls with it.
  Future<void> stop() async {
    final wasOn = _engine != null;
    if (wasOn) _savePosition(spot);
    await _stopReading();
    _shownChapter = null;
    _script?.session.release();
    _script = null;
    if (wasOn) await _controls.hide();
  }

  /// Stops the voice (TTS off, or about to start again elsewhere: the controls stay).
  Future<void> _stopReading() async {
    _run++;
    final engine = _engine;
    _engine = null;
    spot = null;
    _heard = null;
    _paused = false;
    if (engine != null) {
      notifyListeners();
      await engine.dispose();
    }
  }

  @override
  void dispose() {
    unawaited(_commands.cancel());
    unawaited(stop());
    super.dispose();
  }
}

/// The app's TTS. Tests override [speechEngineFactoryProvider] for the engine.
final ttsControllerProvider = Provider<TtsController>((ref) {
  final c = TtsController(ref.read(servicesProvider), ref.read(speechEngineFactoryProvider), ref.read(mediaControlsProvider));
  ref.onDispose(c.dispose);
  return c;
});
