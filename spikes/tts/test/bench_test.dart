// Runs the same speaking code on this computer against models unpacked in
// TTS_MODELS_DIR (one folder per archive), with a sink that only counts.
// Speeds are this computer's, not a phone's.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tts_bench/bench.dart';
import 'package:tts_bench/models.dart';

class _Counting implements PcmSink {
  var rate = 0, samples = 0, released = false;
  @override
  Future<void> start(int sampleRate, void Function(int) onLowBuffer) async => rate = sampleRate;
  @override
  Future<void> feed(Int16List s) async => samples += s.length;
  @override
  Future<void> release() async => released = true;
}

void main() {
  final root = Platform.environment['TTS_MODELS_DIR'];
  final libs = Platform.environment['TTS_LIB_DIR'];
  final paragraphs = File('assets/chapter1.txt').existsSync()
      ? File('assets/chapter1.txt').readAsLinesSync().where((l) => l.trim().isNotEmpty).take(5).toList()
      : <String>[];
  for (final m in models) {
    test('${m.title} speaks', () async {
      final sink = _Counting();
      final run = LiveRun(spec: m, sid: m.sid, threads: 2, paragraphs: paragraphs, sink: sink, libPath: libs, leadSeconds: 1000);
      await run.start('$root/${m.archive}.d/${m.archive}');
      while (!run.finished && run.error == null && run.paragraphsDone < paragraphs.length) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
      // ignore: avoid_print
      print('\n${run.describe()}');
      expect(run.error, isNull);
      expect(run.audioSec, greaterThan(10));
      expect(sink.samples, greaterThan(sink.rate * 10));
      await run.stop();
      expect(sink.released, isTrue);
    }, skip: root == null || paragraphs.isEmpty ? 'set TTS_MODELS_DIR (and TTS_LIB_DIR)' : null, timeout: const Timeout(Duration(minutes: 10)));
  }
}
