import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart';

import 'models.dart';

/// CPU seconds used so far by this whole process (user + system).
double processCpuSeconds() {
  try {
    final stat = File('/proc/self/stat').readAsStringSync();
    final fields = stat.substring(stat.lastIndexOf(')') + 2).split(' ');
    return (int.parse(fields[11]) + int.parse(fields[12])) / 100; // 100 ticks per second
  } on Object {
    return 0;
  }
}

/// Current resident memory in MB.
double residentMb() {
  try {
    final m = RegExp(r'VmRSS:\s+(\d+) kB').firstMatch(File('/proc/self/status').readAsStringSync());
    return m == null ? 0 : int.parse(m.group(1)!) / 1024;
  } on Object {
    return 0;
  }
}

/// How long the voice waits after each kind of punctuation, in seconds.
class Pauses {
  const Pauses({this.comma = 0.25, this.clause = 0.35, this.sentence = 0.5, this.paragraph = 0.9});

  /// After a comma.
  final double comma;

  /// After a semicolon, colon, dash or ellipsis.
  final double clause;

  /// After a full stop, question mark or exclamation mark.
  final double sentence;

  /// At the end of a paragraph.
  final double paragraph;

  String get label => '${comma.toStringAsFixed(2)} , / ${clause.toStringAsFixed(2)} ; / ${sentence.toStringAsFixed(2)} . / ${paragraph.toStringAsFixed(2)} ¶';
}

/// Closing marks that can follow a full stop.
const _closers = "”’\"')]";

const _abbreviations = {'mr', 'mrs', 'ms', 'dr', 'st', 'jr', 'sr', 'vs', 'prof', 'mt', 'no', 'etc'};

/// A paragraph cut at its punctuation: each piece is spoken on its own, then
/// the voice waits for the given seconds. (The voice's own pauses are short;
/// this puts them back where a reader would pause.)
List<(String, double)> pieces(String text, Pauses p) {
  final out = <(String, double)>[];
  final buf = StringBuffer();
  final n = text.length;
  var i = 0;
  while (i < n) {
    final c = text[i];
    buf.write(c);
    i++;
    double? pause;
    if (c == '—' || c == '–') {
      pause = p.clause;
    } else if (',;:'.contains(c)) {
      if (i >= n || text[i] == ' ') pause = c == ',' ? p.comma : p.clause;
    } else if ('.!?…'.contains(c)) {
      final start = i - 1;
      while (i < n && '.!?…'.contains(text[i])) {
        buf.write(text[i]);
        i++;
      }
      final enders = i - start;
      while (i < n && _closers.contains(text[i])) {
        buf.write(text[i]);
        i++;
      }
      if (i >= n || text[i] == ' ') {
        final before = text.substring(0, start).split(RegExp(r'\s+')).last.replaceAll(RegExp(r'^[“‘"\(\[]+'), '').toLowerCase();
        if (c == '…' || enders >= 3) {
          pause = p.clause;
        } else if (c == '.' && _abbreviations.contains(before)) {
          pause = null;
        } else {
          pause = p.sentence;
        }
      }
    }
    if (pause != null) {
      while (i < n && text[i] == ' ') {
        i++;
      }
      out.add((buf.toString().trim(), pause));
      buf.clear();
    }
  }
  if (buf.toString().trim().isNotEmpty) out.add((buf.toString().trim(), 0));
  // A piece with nothing to say (a lone dash or quote mark) only lengthens the wait before it.
  final merged = <(String, double)>[];
  for (final (t, pause) in out) {
    if (!RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(t)) {
      if (merged.isNotEmpty) merged[merged.length - 1] = (merged.last.$1, merged.last.$2 > pause ? merged.last.$2 : pause);
    } else {
      merged.add((t, pause));
    }
  }
  if (merged.isNotEmpty) merged[merged.length - 1] = (merged.last.$1, p.paragraph);
  return merged;
}

/// Replaces names with how they should sound, from lines like `Li Qi Ye = Lee Chee Yeh`
/// (longest first, whole words only).
String respell(String text, String rules) {
  final map = <String, String>{};
  for (final line in rules.split('\n')) {
    final at = line.indexOf('=');
    if (at <= 0) continue;
    final from = line.substring(0, at).trim();
    if (from.isNotEmpty) map[from] = line.substring(at + 1).trim();
  }
  if (map.isEmpty) return text;
  final keys = map.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
  final any = keys.map(RegExp.escape).join('|');
  return text.replaceAllMapped(RegExp('(?<![\\p{L}\\p{N}])($any)(?![\\p{L}\\p{N}])', unicode: true), (m) => map[m.group(1)]!);
}

/// Where speech goes. The app plays it; a test only counts it.
abstract class PcmSink {
  Future<void> start(int sampleRate, void Function(int remainingFrames) onLowBuffer);
  Future<void> feed(Int16List samples);
  Future<void> release();
}

class _Settings {
  const _Settings(this.port, this.modelId, this.modelDir, this.sid, this.threads, this.paragraphs, this.libPath, this.leadSeconds, this.pauses, this.tuning);
  final SendPort port;
  final String modelId, modelDir;
  final int sid, threads;
  final List<String> paragraphs;
  final String? libPath;

  /// How far ahead of what is being played the voice may get (like a real reader would).
  final double leadSeconds;
  final Pauses pauses;
  final Tuning tuning;
}

/// One spoken run of a model: it generates a paragraph at a time in a background
/// isolate, plays each as it arrives, and keeps count of what it costs and of
/// any gaps you would hear.
class LiveRun extends ChangeNotifier {
  LiveRun({required this.spec, required this.sid, required this.threads, required this.paragraphs, required this.sink, this.libPath, this.leadSeconds = 20, this.pauses = const Pauses(), this.tuning = const Tuning(), this.note = ''});

  final ModelSpec spec;
  final int sid, threads;
  final List<String> paragraphs;
  final PcmSink sink;
  final String? libPath;
  final double leadSeconds;
  final Pauses pauses;
  final Tuning tuning;

  /// Anything else worth printing with the numbers (e.g. how many names were respelled).
  final String note;

  var running = false, finished = false, stopped = false;
  String? error;

  double loadSec = 0, rssAfterLoadMb = 0, peakRssMb = 0, audioSec = 0, synthSec = 0, cpuSec = 0;
  double firstSoundSec = 0, firstParagraphSec = 0, worstParagraphRtf = 0, gapSec = 0;
  int chars = 0, paragraphsDone = 0, gaps = 0;

  final _clock = Stopwatch();
  Isolate? _isolate;
  ReceivePort? _port;
  var _sinkStarted = false, _workerDone = false;
  DateTime? _gapStart;
  Future<void> _queue = Future.value();

  double get rtf => audioSec == 0 ? 0 : synthSec / audioSec;
  double get cpuPerAudioMinute => audioSec == 0 ? 0 : cpuSec / (audioSec / 60);

  /// Loads the model from [modelDir] and starts speaking.
  Future<void> start(String modelDir) async {
    running = true;
    _clock.start();
    final port = ReceivePort();
    _port = port;
    port.listen((m) => _queue = _queue.then((_) => _handle(m as List<Object?>)));
    _isolate = await Isolate.spawn(
      _worker,
      _Settings(port.sendPort, spec.id, modelDir, sid, threads, paragraphs, libPath, leadSeconds, pauses, tuning),
      errorsAreFatal: true,
    );
    notifyListeners();
  }

  Future<void> _handle(List<Object?> m) async {
    switch (m[0]) {
      case 'loaded':
        loadSec = m[1]! as double;
        rssAfterLoadMb = m[2]! as double;
        peakRssMb = rssAfterLoadMb;
      case 'chunk':
        final pcm = m[1]! as Int16List;
        final rate = m[2]! as int;
        final s = m[3]! as Map<Object?, Object?>;
        audioSec = s['audio']! as double;
        synthSec = s['synth']! as double;
        cpuSec = s['cpu']! as double;
        chars = s['chars']! as int;
        paragraphsDone = s['paragraphs']! as int;
        firstParagraphSec = s['first']! as double;
        worstParagraphRtf = s['worst']! as double;
        final rss = s['rss']! as double;
        if (rss > peakRssMb) peakRssMb = rss;
        if (!_sinkStarted) {
          _sinkStarted = true;
          firstSoundSec = _clock.elapsedMicroseconds / 1e6;
          await sink.start(rate, _onLowBuffer);
        }
        await sink.feed(pcm);
        if (_gapStart != null) {
          gapSec += DateTime.now().difference(_gapStart!).inMicroseconds / 1e6;
          _gapStart = null;
        }
      case 'done':
        _workerDone = true;
      case 'error':
        error = m[1] as String?;
        await _finish();
    }
    notifyListeners();
  }

  /// The player ran low or dry. Dry while more is still being made is a gap you hear.
  void _onLowBuffer(int remainingFrames) {
    if (remainingFrames != 0) return;
    if (_workerDone) {
      unawaited(_finish());
    } else if (_sinkStarted && _gapStart == null) {
      gaps++;
      _gapStart = DateTime.now();
      notifyListeners();
    }
  }

  Future<void> stop() async {
    stopped = true;
    await _finish();
  }

  Future<void> _finish() async {
    if (finished) return;
    finished = true;
    running = false;
    _clock.stop();
    _isolate?.kill(priority: Isolate.immediate);
    _port?.close();
    await sink.release();
    notifyListeners();
  }

  String describe() => [
        '${spec.title}, voice $sid, $threads thread${threads == 1 ? '' : 's'}${stopped ? ' (stopped early)' : ''}',
        'pauses ${pauses.label}${spec.family == 'piper' ? '; noise ${tuning.noise}/${tuning.noiseW}, length ${tuning.length}' : ''}${note.isEmpty ? '' : '; $note'}',
        'spoke ${audioSec.toStringAsFixed(0)} s from $chars characters ($paragraphsDone paragraphs)',
        'speed: ${rtf.toStringAsFixed(2)} s of work per second of audio (${rtf < 1 ? 'faster than playing' : 'SLOWER than playing'})',
        'CPU: ${cpuPerAudioMinute.toStringAsFixed(1)} CPU-seconds per minute of speech',
        'first sound ${firstSoundSec.toStringAsFixed(1)} s after tapping (model load ${loadSec.toStringAsFixed(1)} s, first paragraph ${firstParagraphSec.toStringAsFixed(2)} s); slowest paragraph ${worstParagraphRtf.toStringAsFixed(2)}x',
        'gaps heard: ${gaps == 0 ? 'none' : '$gaps, ${gapSec.toStringAsFixed(1)} s in all'}',
        'memory: ${rssAfterLoadMb.toStringAsFixed(0)} MB after loading, highest ${peakRssMb.toStringAsFixed(0)} MB while speaking',
        if (error != null) 'ERROR: $error',
      ].join('\n');
}

void _worker(_Settings s) {
  final port = s.port;
  try {
    initBindings(s.libPath);
    final spec = modelById(s.modelId);
    final load = Stopwatch()..start();
    final tts = OfflineTts(OfflineTtsConfig(model: spec.config(s.modelDir, s.threads, tuning: s.tuning)));
    load.stop();
    port.send(['loaded', load.elapsedMicroseconds / 1e6, residentMb()]);

    final cpuStart = processCpuSeconds();
    final played = Stopwatch(); // starts when the first paragraph is ready
    var audio = 0.0, synth = 0.0, first = 0.0, worst = 0.0, rss = 0.0;
    var chars = 0;
    for (var i = 0; i < s.paragraphs.length; i++) {
      // Keep only a little ahead of the listener.
      while (played.isRunning && audio - played.elapsedMicroseconds / 1e6 > s.leadSeconds) {
        sleep(const Duration(milliseconds: 200));
      }
      final text = s.paragraphs[i];
      final one = Stopwatch()..start();
      final parts = <Int16List>[];
      var rate = 0;
      var made = 0.0;
      for (final (piece, pause) in pieces(text, s.pauses)) {
        final g = tts.generate(text: piece, sid: s.sid, speed: 1.0);
        if (g.samples.isEmpty) continue;
        rate = g.sampleRate;
        final pcm = Int16List(g.samples.length);
        for (var k = 0; k < pcm.length; k++) {
          pcm[k] = (g.samples[k] * 32767).round().clamp(-32768, 32767);
        }
        parts.add(pcm);
        made += pcm.length / rate;
        if (pause > 0) {
          parts.add(Int16List((pause * rate).round()));
          made += pause;
        }
      }
      one.stop();
      final seconds = made;
      final work = one.elapsedMicroseconds / 1e6;
      synth += work;
      audio += seconds;
      chars += text.length;
      if (i == 0) {
        first = work;
        played.start();
      }
      if (seconds > 1 && work / seconds > worst) worst = work / seconds;
      final now = residentMb();
      if (now > rss) rss = now;
      final pcm = Int16List(parts.fold<int>(0, (n, a) => n + a.length));
      var at = 0;
      for (final part in parts) {
        pcm.setRange(at, at + part.length, part);
        at += part.length;
      }
      port.send([
        'chunk',
        pcm,
        rate,
        {'audio': audio, 'synth': synth, 'cpu': processCpuSeconds() - cpuStart, 'chars': chars, 'paragraphs': i + 1, 'first': first, 'worst': worst, 'rss': rss},
      ]);
    }
    tts.free();
    port.send(['done']);
  } on Object catch (e) {
    port.send(['error', '$e']);
  }
}
