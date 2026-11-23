import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:storage/storage.dart';

import '../core/app_log.dart';
import '../core/services.dart';
import '../reader/content.dart';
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
    required this.services,
    required this.novel,
    required this.chapters,
    required this.grouped,
    required this.continueChapters,
    required this.hideNotes,
    required this.pronunciations,
    required Map<int, ChapterContent> loaded,
    required int chapter,
    this.block = 0,
    this.inBlock = 0,
  })  : _loaded = loaded,
        _first = chapter;

  /// Where in the first chapter reading starts: the block, and the offset in its displayed text.
  final int block, inBlock;

  final AppServices services;
  final NovelRow novel;
  final List<ChapterWithState> chapters;

  /// Chapters are grouped by section, and a section's end ends the column.
  final bool grouped;

  /// Run on into the following chapters (the TTS setting); otherwise one chapter only.
  final bool continueChapters;
  final bool hideNotes;

  /// Respellings applied to what is said.
  final Pronunciations pronunciations;

  final Map<int, ChapterContent> _loaded;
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

  int _neighbour(int index) {
    final n = index + 1;
    if (n >= chapters.length) return -1;
    return grouped && chapters[n].chapter.section != chapters[index].chapter.section ? -1 : n;
  }

  Future<void> _addNext() async {
    final next = _segments.isEmpty ? _first : (continueChapters ? _neighbour(_segments.last.chapter) : -1);
    if (next < 0) {
      _ended = true;
      return;
    }
    var content = _loaded[next];
    if (content == null) {
      final html = await services.novels.storedChapterHtml(novel, chapters[next].chapter.path);
      if (html == null) {
        _ended = true;
        services.log.debug(LogSource.reader, 'TTS: stops after ${chapters[_segments.last.chapter].chapter.path}: the next chapter is not on the device');
        return;
      }
      content = cleanChapter(html);
    }
    final first = _segments.isEmpty;
    _segments.add((
      chapter: next,
      paragraphs: paragraphsFrom(content,
          fromBlock: first ? block : 0, fromOffset: first ? inBlock : 0, skip: hideNotes ? content.hideable : const {}, pronunciations: pronunciations),
    ));
  }
}

/// TTS for the whole app: one engine, one novel at a time. It lives outside the reader screen,
/// so reading carries on when the reader is rebuilt (a chapter jump replaces it); a reader shows
/// what is being spoken ([spot]) and moves it ([jumpTo]). When no reader is attached for a
/// moment, it stops.
class TtsController extends ChangeNotifier {
  TtsController(this._services, this._buildEngine);

  final AppServices _services;
  final SpeechEngine Function(TtsSettings) _buildEngine;

  SpeechEngine? _engine;
  NovelTtsScript? _script;
  TtsSettings _settings = const TtsSettings();
  var _run = 0;

  /// The novel being read, while TTS is on.
  String? get novelId => _engine == null ? null : _script?.novel.id;
  bool get active => _engine != null;

  /// The sentence being spoken; null until speech starts.
  TtsSpot? spot;

  /// Starts reading [script] at paragraph [from] (stopping anything already being read).
  Future<void> start(NovelTtsScript script, TtsSettings settings, {required int from}) async {
    await stop();
    _settings = settings;
    _script = script;
    _engine = _buildEngine(settings);
    spot = null;
    notifyListeners();
    _speak(from);
  }

  void _speak(int from) {
    final run = ++_run;
    final engine = _engine!, script = _script!;
    () async {
      try {
        await for (final p in engine.speak(script, from: from)) {
          if (run != _run) return;
          final where = script.at(p.paragraph);
          if (where == null || p.sentence >= where.paragraph.sentences.length) continue;
          final s = where.paragraph.sentences[p.sentence];
          spot = (chapter: where.chapter, block: where.paragraph.block, start: s.start, end: s.end);
          notifyListeners();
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
    if (_engine == null) return false;
    // Retire the current reading loop first: stopping the engine ends it, and a loop that ends
    // on its own means "nothing left to read", which would turn TTS off.
    _run++;
    await start(script, _settings, from: 0);
    return true;
  }

  Future<void> stop() async {
    _run++;
    final engine = _engine;
    _engine = null;
    spot = null;
    _detachTimer?.cancel();
    if (engine != null) {
      notifyListeners();
      await engine.dispose();
    }
  }

  var _attached = 0;
  Timer? _detachTimer;

  /// A reader screen is showing (it shows and moves what is spoken).
  void attach() {
    _attached++;
    _detachTimer?.cancel();
  }

  /// A reader screen closed. If none is back within a moment (a chapter jump replaces the
  /// reader), TTS stops: leaving the reader ends it, for now (no background playback yet).
  void detach() {
    _attached--;
    if (_attached > 0 || _engine == null) return;
    _detachTimer?.cancel();
    _detachTimer = Timer(const Duration(seconds: 2), () {
      if (_attached == 0) unawaited(stop());
    });
  }

  @override
  void dispose() {
    unawaited(stop());
    super.dispose();
  }
}

/// The app's TTS. Tests override [speechEngineFactoryProvider] for the engine.
final ttsControllerProvider = Provider<TtsController>((ref) {
  final c = TtsController(ref.read(servicesProvider), ref.read(speechEngineFactoryProvider));
  ref.onDispose(c.dispose);
  return c;
});
