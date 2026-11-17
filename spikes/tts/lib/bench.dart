import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart';

import 'models.dart';

class BenchRequest {
  const BenchRequest({
    required this.modelId,
    required this.modelDir,
    required this.threads,
    required this.paragraphs,
    required this.wavPath,
    this.wavSeconds = 90,
    this.libPath,
  });
  final String modelId, modelDir, wavPath;
  final int threads, wavSeconds;
  final List<String> paragraphs;

  /// Folder holding the native libraries (only off Android).
  final String? libPath;
}

class BenchResult {
  const BenchResult({
    required this.modelId,
    required this.threads,
    required this.chars,
    required this.paragraphs,
    required this.audioSec,
    required this.synthSec,
    required this.loadSec,
    required this.cpuSec,
    required this.rssAfterLoadMb,
    required this.peakRssMb,
    required this.firstAudioSec,
    required this.worstParagraphRtf,
    required this.stalls,
    required this.stallSec,
    required this.wavPath,
  });

  final String modelId, wavPath;
  final int threads, chars, paragraphs, stalls;
  final double audioSec, synthSec, loadSec, cpuSec, rssAfterLoadMb, peakRssMb, firstAudioSec, worstParagraphRtf, stallSec;

  /// Synthesis time per second of audio (below 1 is faster than playing).
  double get rtf => synthSec / audioSec;

  /// CPU seconds spent per minute of speech: what the battery pays.
  double get cpuPerAudioMinute => cpuSec / (audioSec / 60);

  String describe(ModelSpec m) => [
        '${m.title}, $threads thread${threads == 1 ? '' : 's'}',
        'audio ${audioSec.toStringAsFixed(0)} s from $chars characters ($paragraphs paragraphs)',
        'speed: ${rtf.toStringAsFixed(2)} s of work per second of audio (${rtf < 1 ? 'faster than playing' : 'SLOWER than playing'})',
        'CPU: ${cpuPerAudioMinute.toStringAsFixed(1)} CPU-seconds per minute of speech',
        'first paragraph ready in ${firstAudioSec.toStringAsFixed(2)} s; slowest paragraph ${worstParagraphRtf.toStringAsFixed(2)}x',
        'live playback: ${stalls == 0 ? 'no gaps' : '$stalls gaps, ${stallSec.toStringAsFixed(1)} s total'} (synthesising ahead, starting after the first paragraph)',
        'memory: ${rssAfterLoadMb.toStringAsFixed(0)} MB after loading, highest ${peakRssMb.toStringAsFixed(0)} MB while speaking; load ${loadSec.toStringAsFixed(1)} s',
      ].join('\n');
}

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

/// (current, peak) resident memory in MB.
(double, double) memoryMb() {
  try {
    double read(String text, String key) {
      final m = RegExp('$key:\\s+(\\d+) kB').firstMatch(text);
      return m == null ? 0 : int.parse(m.group(1)!) / 1024;
    }

    final status = File('/proc/self/status').readAsStringSync();
    return (read(status, 'VmRSS'), read(status, 'VmHWM'));
  } on Object {
    return (0, 0);
  }
}

/// Loads the model and speaks every paragraph, in a background isolate.
Future<BenchResult> runBench(BenchRequest r) => Isolate.run(() => _bench(r));

BenchResult _bench(BenchRequest r) {
  initBindings(r.libPath);
  final spec = modelById(r.modelId);
  final load = Stopwatch()..start();
  final tts = OfflineTts(OfflineTtsConfig(model: spec.config(r.modelDir, r.threads)));
  load.stop();
  final (rssAfterLoad, _) = memoryMb();

  final cpuStart = processCpuSeconds();
  final synthTimes = <double>[], audioTimes = <double>[];
  final kept = <Float32List>[];
  var keptSeconds = 0.0, rate = 0;
  var chars = 0;
  var synthTotal = 0.0;
  var peakRss = rssAfterLoad;
  for (final p in r.paragraphs) {
    final one = Stopwatch()..start();
    final audio = tts.generate(text: p, sid: spec.sid, speed: 1.0);
    one.stop();
    synthTotal += one.elapsedMicroseconds / 1e6;
    chars += p.length;
    rate = audio.sampleRate;
    final (rssNow, _) = memoryMb();
    if (rssNow > peakRss) peakRss = rssNow;
    final seconds = audio.samples.length / audio.sampleRate;
    synthTimes.add(one.elapsedMicroseconds / 1e6);
    audioTimes.add(seconds);
    if (keptSeconds < r.wavSeconds) {
      kept.add(audio.samples);
      keptSeconds += seconds;
    }
  }
  final cpu = processCpuSeconds() - cpuStart;
  final peak = peakRss; // the highest resident memory seen while this model ran (not the whole process's lifetime peak)
  tts.free();

  // Played back to back, starting once the first paragraph is ready, with the next one made while this plays.
  var made = 0.0, played = synthTimes.first, stalls = 0, stallSec = 0.0;
  for (var i = 0; i < synthTimes.length; i++) {
    made += synthTimes[i];
    if (i > 0 && made > played) {
      stalls++;
      stallSec += made - played;
      played = made;
    }
    played += audioTimes[i];
  }

  if (kept.isNotEmpty) {
    final total = kept.fold<int>(0, (n, a) => n + a.length);
    final all = Float32List(total);
    var at = 0;
    for (final a in kept) {
      all.setRange(at, at + a.length, a);
      at += a.length;
    }
    writeWave(filename: r.wavPath, samples: all, sampleRate: rate);
  }

  double worst = 0;
  for (var i = 0; i < synthTimes.length; i++) {
    if (audioTimes[i] > 1 && synthTimes[i] / audioTimes[i] > worst) worst = synthTimes[i] / audioTimes[i];
  }
  return BenchResult(
    modelId: r.modelId,
    threads: r.threads,
    chars: chars,
    paragraphs: r.paragraphs.length,
    audioSec: audioTimes.fold(0.0, (a, b) => a + b),
    synthSec: synthTotal,
    loadSec: load.elapsedMicroseconds / 1e6,
    cpuSec: cpu,
    rssAfterLoadMb: rssAfterLoad,
    peakRssMb: peak,
    firstAudioSec: synthTimes.first,
    worstParagraphRtf: worst,
    stalls: stalls,
    stallSec: stallSec,
    wavPath: r.wavPath,
  );
}
