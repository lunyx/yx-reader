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
  for (final m in allModels.where((m) => root != null && Directory('$root/${m.archive}.d/${m.archive}').existsSync())) {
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

  test('pauses at punctuation lengthen the speech by about the pauses asked for', () async {
    final m = modelById('piper-en_US-lessac-medium');
    Future<LiveRun> speak(Pauses pauses) async {
      final run = LiveRun(spec: m, sid: 0, threads: 2, paragraphs: paragraphs.take(3).toList(), sink: _Counting(), libPath: libs, leadSeconds: 1000, pauses: pauses);
      await run.start('$root/${m.archive}.d/${m.archive}');
      while (run.paragraphsDone < 3 && run.error == null) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      final audio = run.audioSec;
      await run.stop();
      return run..audioSec = audio;
    }

    final none = await speak(const Pauses(comma: 0, clause: 0, sentence: 0, paragraph: 0));
    final long = await speak(const Pauses(comma: 0.5, clause: 0.5, sentence: 0.5, paragraph: 0.5));
    final pieceCount = paragraphs.take(3).fold<int>(0, (n, p) => n + pieces(p, const Pauses()).length);
    // ignore: avoid_print
    print('no pauses ${none.audioSec.toStringAsFixed(1)} s, 0.5 s pauses ${long.audioSec.toStringAsFixed(1)} s, $pieceCount pieces');
    expect(long.audioSec - none.audioSec, closeTo(pieceCount * 0.5, 1.0));
  }, skip: root == null || paragraphs.isEmpty || !Directory('$root/vits-piper-en_US-lessac-medium.d').existsSync() ? 'needs the Piper lessac model' : null, timeout: const Timeout(Duration(minutes: 5)));
}
