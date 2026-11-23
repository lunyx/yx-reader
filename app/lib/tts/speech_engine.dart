import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_edge_tts/flutter_edge_tts.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';

import '../core/app_log.dart';
import 'spoken_text.dart';

/// What to speak: paragraphs (each a list of sentences) on demand, so an engine can look ahead
/// (into later chapters) without everything being loaded up front.
abstract class SpeechScript {
  /// Paragraph [index]'s sentences, or null past the end. May read from disk; never from the network.
  Future<List<String>?> paragraph(int index);
}

/// A fixed list of paragraphs.
class ListScript implements SpeechScript {
  const ListScript(this.paragraphs);
  final List<List<String>> paragraphs;
  @override
  Future<List<String>?> paragraph(int index) async => index < paragraphs.length ? paragraphs[index] : null;
}

/// Where speech is: paragraph [paragraph] of the script, its sentence [sentence], and the word
/// being said in it ([word], counted from 0 as [wordsBefore] counts; 0 at a sentence's start).
typedef TtsProgress = ({int paragraph, int sentence, int word});

/// Speaks text aloud. Our own narrow interface so engines can be swapped (system
/// voices, online voices, on-device neural voices), like the JS engine. See
/// docs/architecture/tts.md.
abstract class SpeechEngine {
  /// Speaks [script] from paragraph [from] to its end. The stream gives each sentence as it
  /// starts and, where the voice reports them, each word after its first; it closes when all is
  /// spoken or [stop] is called.
  Stream<TtsProgress> speak(SpeechScript script, {int from = 0});

  /// Stops speaking; the stream from [speak] closes.
  Future<void> stop();

  Future<void> dispose();
}

/// The platform's own voices through `flutter_tts`: the phone's speech engine
/// (usually Google's) on Android, Microsoft's voices on Windows. One sentence at a
/// time, so the engine handles each sentence's intonation and the pauses between.
class SystemSpeechEngine implements SpeechEngine {
  /// [speed] 1.0 is normal (flutter_tts counts 0.5 as normal).
  SystemSpeechEngine({double speed = 1.0}) {
    _tts
      ..setCompletionHandler(_finish)
      ..setCancelHandler(_finish)
      ..setErrorHandler((_) => _finish())
      ..setProgressHandler((text, start, end, word) => _onWord?.call(start));
    unawaited(_tts.setSpeechRate((0.5 * speed).clamp(0.0, 1.0)));
  }

  final _tts = FlutterTts();
  Completer<void>? _speaking;
  var _run = 0;

  /// The sentence being said: told where each word starts in it.
  void Function(int start)? _onWord;

  void _finish() {
    final c = _speaking;
    _speaking = null;
    if (c != null && !c.isCompleted) c.complete();
  }

  Future<void> _say(String text) async {
    _finish();
    final done = _speaking = Completer<void>();
    await _tts.speak(text);
    return done.future;
  }

  @override
  Stream<TtsProgress> speak(SpeechScript script, {int from = 0}) {
    final run = ++_run;
    final out = StreamController<TtsProgress>();
    () async {
      try {
        for (var p = from;; p++) {
          final sentences = await script.paragraph(p);
          if (sentences == null || run != _run) return;
          for (var s = 0; s < sentences.length; s++) {
            if (run != _run) return;
            final text = sentences[s];
            out.add((paragraph: p, sentence: s, word: 0));
            var last = 0;
            _onWord = (start) {
              final word = wordsBefore(text, start);
              if (run == _run && word > last) {
                last = word;
                out.add((paragraph: p, sentence: s, word: word));
              }
            };
            await _say(text);
          }
        }
      } finally {
        _onWord = null;
        await out.close();
      }
    }();
    return out.stream;
  }

  @override
  Future<void> stop() async {
    _run++;
    // Not every platform reports a cancel, so the pending sentence is completed here.
    _finish();
    await _tts.stop();
  }

  @override
  Future<void> dispose() => stop();
}

/// How the online voice buffers, waits and retries (the TTS settings' advanced part).
class TtsTuning {
  const TtsTuning({
    this.bufferAhead = const Duration(minutes: 5),
    this.requestTimeout = const Duration(seconds: 10),
    this.waitBeforeFallback = const Duration(seconds: 3),
    this.retryAfter = const Duration(seconds: 15),
    this.retryAfterMax = const Duration(seconds: 30),
    this.maxRequestChars = 1000,
    this.keepPlayed = const Duration(minutes: 1),
  });

  /// How much audio to keep ready ahead of what is playing (rides out dead zones).
  final Duration bufferAhead;

  /// A request that receives nothing for this long has stalled: it is given up and tried again.
  /// (A long request can take several seconds in all; only silence counts.)
  final Duration requestTimeout;

  /// How long a part may be late when its turn comes before the fallback voice reads it.
  final Duration waitBeforeFallback;

  /// The wait before trying again after a failed request, doubling up to [retryAfterMax].
  final Duration retryAfter, retryAfterMax;

  /// The most text sent in one request (short paragraphs are merged up to this).
  final int maxRequestChars;

  /// How much audio already played is kept, so stepping back a little needs no new request.
  final Duration keepPlayed;
}

/// Fetched audio for a request: the file, when each of its sentences and words starts, and its size.
typedef _Audio = ({File file, List<({TtsProgress at, Duration time})> marks, int bytes});

/// A request's worth of text ([ChunkPiece]s) and its audio once fetched.
class _Part {
  _Part(this.pieces);
  final List<ChunkPiece> pieces;
  int get first => pieces.first.paragraph;
  int get last => pieces.last.paragraph;
  String get text => chunkText(pieces);
  final ready = Completer<_Audio>();
  int bytes = 0;

  /// Its turn came before the audio did: the fallback read it; the fetcher skips it.
  var passed = false;
}

/// Microsoft's online neural voices (the ones Edge reads with), through the
/// `flutter_edge_tts` package. Unofficial: Microsoft offers the service for Edge, so it
/// can change or stop without notice; the [fallback] engine speaks whenever it can't.
///
/// Requests go out one at a time, at most one a second, keeping [TtsTuning.bufferAhead] of
/// audio ready, so a dead zone shorter than that isn't heard. The first request is one
/// paragraph so speech starts at once; then short paragraphs are merged. A failed request is
/// tried again after a growing wait, for as long as the run lasts: the buffer covers the
/// gap, and when it runs dry the fallback reads that part and the online voice takes over
/// again as soon as a request works. Word timings from the service give when each sentence
/// starts, followed with the player's position.
class EdgeSpeechEngine implements SpeechEngine {
  EdgeSpeechEngine({
    required this.fallback,
    this.voice = 'en-US-AriaNeural',
    this.speed = 1.0,
    this.tuning = const TtsTuning(),
    this.log,
  });

  final SpeechEngine fallback;
  final String voice;

  /// 1.0 is normal. Applied by the service, so the audio is already at this speed and the
  /// buffer (measured in audio) is listening time.
  final double speed;
  final TtsTuning tuning;
  final void Function(LogLevel level, String message)? log;

  /// 48 kbit/s MP3 (the same quality for speech as 96, half the size): bytes per second, for the buffer.
  static const _bytesPerSecond = 48000 ~/ 8;

  late final _edge = FlutterEdgeTts(voice: voice, outputFormat: EdgeTtsOutputFormat.audio24Khz48KbitrateMonoMp3, enableWordBoundary: true);
  /// Asks for no audio focus on Android: the media controls (the media session plugin) own it,
  /// so calls pause TTS and navigation prompts pause it instead of ducking it.
  late final _player = () {
    final player = AudioPlayer();
    if (Platform.isAndroid) {
      unawaited(player.setAudioContext(AudioContext(android: const AudioContextAndroid(audioFocus: AndroidAudioFocus.none, contentType: AndroidContentType.speech))));
    }
    return player;
  }();
  var _run = 0;
  Completer<void>? _playing;
  var _cleaned = false;

  @override
  Stream<TtsProgress> speak(SpeechScript script, {int from = 0}) async* {
    final run = ++_run;
    final dir = Directory('${(await getTemporaryDirectory()).path}${Platform.pathSeparator}yx-tts');
    if (!_cleaned) {
      // Files left by a run the app was closed in the middle of.
      _cleaned = true;
      if (dir.existsSync()) await dir.delete(recursive: true).then((_) {}, onError: (Object _) {});
    }
    dir.createSync(recursive: true);
    final parts = <_Part>[];
    var built = false; // all of the script is in parts
    var turn = 0; // the part playing (or next to)
    final grew = StreamController<void>.broadcast();

    double secondsAhead() {
      var bytes = 0;
      for (var i = turn; i < parts.length; i++) {
        bytes += parts[i].bytes;
      }
      return bytes / _bytesPerSecond;
    }

    final chunker = RequestChunker(script.paragraph, max: tuning.maxRequestChars, from: from);

    // The fetcher: one request at a time, staying bufferAhead ahead, retrying with a growing wait.
    unawaited(() async {
      var wait = tuning.retryAfter;
      var lastStart = DateTime.fromMillisecondsSinceEpoch(0);
      var index = 0;
      while (run == _run) {
        if (secondsAhead() >= tuning.bufferAhead.inSeconds) {
          await Future<void>.delayed(const Duration(seconds: 1));
          continue;
        }
        if (index == parts.length) {
          final pieces = await chunker.next();
          if (run != _run) return;
          if (pieces == null) {
            built = true;
            grew.add(null);
            return;
          }
          parts.add(_Part(pieces));
          grew.add(null);
        }
        final part = parts[index];
        if (part.passed) {
          index++;
          continue;
        }
        // At most one request a second, once there is something in hand (at the start, speed matters).
        final sinceLast = DateTime.now().difference(lastStart);
        if (secondsAhead() > 30 && sinceLast < const Duration(seconds: 1)) await Future<void>.delayed(const Duration(seconds: 1) - sinceLast);
        lastStart = DateTime.now();
        final audio = await _fetch(part, File('${dir.path}${Platform.pathSeparator}$run-$index.mp3'));
        if (run != _run) {
          // Stopped while this was on its way: nobody will play it.
          if (audio != null) unawaited(_delete(audio.file));
          return;
        }
        if (audio == null) {
          log?.call(LogLevel.warn, 'TTS (Edge): request failed; trying again in ${wait.inSeconds} s (${secondsAhead().round()} s of audio ready)');
          await Future<void>.delayed(wait);
          wait = Duration(seconds: math.min(wait.inSeconds * 2, tuning.retryAfterMax.inSeconds));
          continue;
        }
        wait = tuning.retryAfter;
        if (part.passed) {
          unawaited(_delete(audio.file));
        } else {
          part.bytes = audio.bytes;
          part.ready.complete(audio);
        }
        index++;
      }
    }());

    try {
      for (turn = 0;; turn++) {
        while (turn >= parts.length && !built && run == _run) {
          await grew.stream.first;
        }
        if (run != _run || turn >= parts.length) return;
        final part = parts[turn];
        _Audio? audio;
        try {
          audio = await part.ready.future.timeout(tuning.waitBeforeFallback);
        } on TimeoutException {
          part.passed = true;
          log?.call(LogLevel.warn, 'TTS (Edge): paragraphs ${part.first + 1}-${part.last + 1} not ready after ${tuning.waitBeforeFallback.inSeconds} s; the system voice reads them');
        }
        if (run != _run) return;
        if (audio == null) {
          final paragraphs = [for (final piece in part.pieces) piece.sentences];
          await for (final p in fallback.speak(ListScript(paragraphs))) {
            final piece = part.pieces[p.paragraph];
            yield (paragraph: piece.paragraph, sentence: piece.firstSentence + p.sentence, word: p.word);
          }
          continue;
        }
        yield* _play(audio, run);
        part.bytes = 0;
        unawaited(_delete(audio.file));
      }
    } finally {
      if (run == _run) _run++; // ends the fetcher
      await grew.close();
      // Audio fetched and not played (stopped, or the screen closed): nothing will use it.
      for (var i = turn; i < parts.length; i++) {
        if (parts[i].ready.isCompleted) unawaited(parts[i].ready.future.then((a) => _delete(a.file)));
      }
    }
  }

  /// One request, tried once more at once; null when both failed.
  Future<_Audio?> _fetch(_Part part, File into) async {
    final text = part.text;
    for (var attempt = 0; attempt < 2; attempt++) {
      final sw = Stopwatch()..start();
      try {
        final bytes = BytesBuilder(copy: false);
        final words = <(String, int)>[];
        // Silence for requestTimeout is a stall; a long request still streaming is fine.
        await for (final event in _edge.synthesizeStream(text, prosody: EdgeTtsProsody(rate: speed.toStringAsFixed(2))).timeout(tuning.requestTimeout)) {
          if (event is EdgeTtsAudioChunkEvent) {
            bytes.add(event.chunk);
          } else if (event is EdgeTtsMetadataEvent) {
            for (final m in event.metadata.items) {
              if (m.type == 'WordBoundary' && m.data.text != null) words.add((m.data.text!.text, m.data.offset));
            }
          }
        }
        final audioBytes = bytes.takeBytes();
        if (audioBytes.isNotEmpty) {
          await into.writeAsBytes(audioBytes, flush: true);
          final marks = [for (final m in speechMarks(part.pieces, words)) (at: (paragraph: m.paragraph, sentence: m.sentence, word: m.word), time: m.time)];
          log?.call(LogLevel.debug, 'TTS (Edge): ${text.length} chars in ${sw.elapsedMilliseconds} ms (${audioBytes.length ~/ 1024} KB, ${words.length} word timings)');
          return (file: into, marks: marks, bytes: audioBytes.length);
        }
        log?.call(LogLevel.warn, 'TTS (Edge): no audio for ${text.length} chars; text: ${_preview(text)}');
      } on Object catch (e) {
        log?.call(LogLevel.warn, 'TTS (Edge): request failed after ${sw.elapsedMilliseconds} ms: $e; text: ${_preview(text)}');
      }
    }
    return null;
  }

  /// The start of [text] for the log, with anything outside printable ASCII shown as its code.
  static String _preview(String text) {
    final head = text.length > 120 ? '${text.substring(0, 120)}…' : text;
    return head.runes.map((r) => r >= 0x20 && r < 0x7F ? String.fromCharCode(r) : '<U+${r.toRadixString(16).toUpperCase().padLeft(4, '0')}>').join();
  }

  /// Plays [audio], giving each sentence and word as the player reaches it.
  Stream<TtsProgress> _play(_Audio audio, int run) {
    final out = StreamController<TtsProgress>();
    var next = 0;
    void reach(Duration position) {
      while (next < audio.marks.length && audio.marks[next].time <= position) {
        if (!out.isClosed) out.add(audio.marks[next].at);
        next++;
      }
    }

    final done = _playing = Completer<void>();
    final subs = [
      _player.onPositionChanged.listen(reach),
      _player.onPlayerComplete.listen((_) {
        if (!done.isCompleted) done.complete();
      }),
    ];
    reach(Duration.zero);
    () async {
      try {
        await _player.play(DeviceFileSource(audio.file.path));
        await done.future;
      } finally {
        for (final s in subs) {
          await s.cancel();
        }
        await out.close();
      }
    }();
    return out.stream;
  }

  static Future<void> _delete(File f) => f.delete().then((_) {}, onError: (Object _) {});

  @override
  Future<void> stop() async {
    _run++;
    final p = _playing;
    if (p != null && !p.isCompleted) p.complete();
    await Future.wait([_player.stop(), fallback.stop()]);
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _player.dispose();
    await _edge.dispose();
  }
}
