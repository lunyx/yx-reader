// Runs the benchmark on this computer against models unpacked in TTS_MODELS_DIR
// (one folder per archive), to check the code path before it goes on a phone.
// The speeds are this computer's, not a phone's.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tts_bench/bench.dart';
import 'package:tts_bench/models.dart';

void main() {
  final root = Platform.environment['TTS_MODELS_DIR'];
  final libs = Platform.environment['TTS_LIB_DIR'];
  final paragraphs = File('assets/chapter1.txt').existsSync()
      ? File('assets/chapter1.txt').readAsLinesSync().where((l) => l.trim().isNotEmpty).take(14).toList()
      : <String>[];
  for (final m in models) {
    test('${m.title} speaks', () async {
      final dir = '$root/${m.archive}.d/${m.archive}';
      final r = await runBench(BenchRequest(
        modelId: m.id,
        modelDir: dir,
        threads: 2,
        paragraphs: paragraphs,
        wavPath: '${Directory.systemTemp.path}/${m.id}.wav',
        libPath: libs,
      ));
      // ignore: avoid_print
      print('\n${r.describe(m)}');
      expect(r.audioSec, greaterThan(20));
      expect(File(r.wavPath).lengthSync(), greaterThan(100000));
    }, skip: root == null || paragraphs.isEmpty ? 'set TTS_MODELS_DIR (and TTS_LIB_DIR)' : null, timeout: const Timeout(Duration(minutes: 10)));
  }
}
