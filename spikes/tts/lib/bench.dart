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

/// Where speech goes. The app plays it; a test only counts it.
abstract class PcmSink {
  Future<void> start(int sampleRate, void Function(int remainingFrames) onLowBuffer);
  Future<void> feed(Int16List samples);
  Future<void> release();
}

class _Settings {
  const _Settings(this.port, this.modelId, this.modelDir, this.sid, this.threads, this.paragraphs, this.libPath, this.leadSeconds);
  final SendPort port;
  final String modelId, modelDir;
  final int sid, threads;
  final List<String> paragraphs;
  final String? libPath;

  /// How far ahead of what is being played the voice may get (like a real reader would).
  final double leadSeconds;
}

/// One spoken run of a model: it generates a paragraph at a time in a background
/// isolate, plays each as it arrives, and keeps count of what it costs and of
/// any gaps you would hear.
class LiveRun extends ChangeNotifier {
  LiveRun({required this.spec, required this.sid, required this.threads, required this.paragraphs, required this.sink, this.libPath, this.leadSeconds = 20});

  final ModelSpec spec;
  final int sid, threads;
  final List<String> paragraphs;
  final PcmSink sink;
  final String? libPath;
  final double leadSeconds;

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
      _Settings(port.sendPort, spec.id, modelDir, sid, threads, paragraphs, libPath, leadSeconds),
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
    final tts = OfflineTts(OfflineTtsConfig(model: spec.config(s.modelDir, s.threads)));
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
      final g = tts.generate(text: text, sid: s.sid, speed: 1.0);
      one.stop();
      final seconds = g.samples.length / g.sampleRate;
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
      final pcm = Int16List(g.samples.length);
      for (var k = 0; k < pcm.length; k++) {
        pcm[k] = (g.samples[k] * 32767).round().clamp(-32768, 32767);
      }
      port.send([
        'chunk',
        pcm,
        g.sampleRate,
        {'audio': audio, 'synth': synth, 'cpu': processCpuSeconds() - cpuStart, 'chars': chars, 'paragraphs': i + 1, 'first': first, 'worst': worst, 'rss': rss},
      ]);
    }
    tts.free();
    port.send(['done']);
  } on Object catch (e) {
    port.send(['error', '$e']);
  }
}
