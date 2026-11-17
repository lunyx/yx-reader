import 'package:sherpa_onnx/sherpa_onnx.dart';

/// A voice model that can be downloaded and benchmarked.
class ModelSpec {
  const ModelSpec({
    required this.id,
    required this.title,
    required this.archive,
    required this.mb,
    required this.license,
    required this.voice,
    required this.sid,
    required this.maxVoice,
    required this.family,
  });

  final String id, title, archive, license, voice, family;

  /// Download size in MB (the archive).
  final int mb;

  /// Speaker number to start with, and the highest one to offer.
  final int sid, maxVoice;

  Uri get url => Uri.parse('https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/$archive.tar.bz2');

  OfflineTtsModelConfig config(String dir, int threads) {
    switch (family) {
      case 'kokoro-multi':
        return OfflineTtsModelConfig(
          kokoro: OfflineTtsKokoroModelConfig(
            model: '$dir/model.int8.onnx',
            voices: '$dir/voices.bin',
            tokens: '$dir/tokens.txt',
            dataDir: '$dir/espeak-ng-data',
            lexicon: '$dir/lexicon-us-en.txt',
          ),
          numThreads: threads,
        );
      case 'kokoro-en':
        return OfflineTtsModelConfig(
          kokoro: OfflineTtsKokoroModelConfig(
            model: '$dir/model.int8.onnx',
            voices: '$dir/voices.bin',
            tokens: '$dir/tokens.txt',
            dataDir: '$dir/espeak-ng-data',
          ),
          numThreads: threads,
        );
      case 'kitten':
        return OfflineTtsModelConfig(
          kitten: OfflineTtsKittenModelConfig(
            model: '$dir/model.int8.onnx',
            voices: '$dir/voices.bin',
            tokens: '$dir/tokens.txt',
            dataDir: '$dir/espeak-ng-data',
          ),
          numThreads: threads,
        );
      case 'piper':
        return OfflineTtsModelConfig(
          vits: OfflineTtsVitsModelConfig(
            model: '$dir/en_US-lessac-medium.onnx',
            tokens: '$dir/tokens.txt',
            dataDir: '$dir/espeak-ng-data',
          ),
          numThreads: threads,
        );
    }
    throw StateError('unknown family $family');
  }
}

const models = <ModelSpec>[
  ModelSpec(
    id: 'kokoro-v1',
    title: 'Kokoro v1.0 (int8)',
    archive: 'kokoro-int8-multi-lang-v1_0',
    mb: 126,
    license: 'Apache-2.0',
    voice: 'voice 3',
    sid: 3,
    maxVoice: 10,
    family: 'kokoro-multi',
  ),
  ModelSpec(
    id: 'kokoro-v019',
    title: 'Kokoro v0.19 (int8, English)',
    archive: 'kokoro-int8-en-v0_19',
    mb: 98,
    license: 'Apache-2.0',
    voice: 'voice 1',
    sid: 1,
    maxVoice: 10,
    family: 'kokoro-en',
  ),
  ModelSpec(
    id: 'piper-lessac',
    title: 'Piper lessac (medium)',
    archive: 'vits-piper-en_US-lessac-medium',
    mb: 64,
    license: 'voice data: Blizzard 2013 licence',
    voice: 'single voice',
    sid: 0,
    maxVoice: 0,
    family: 'piper',
  ),
  ModelSpec(
    id: 'kitten-v08',
    title: 'Kitten nano v0.8 (int8)',
    archive: 'kitten-nano-en-v0_8-int8',
    mb: 30,
    license: 'Apache-2.0',
    voice: 'voice 0',
    sid: 0,
    maxVoice: 7,
    family: 'kitten',
  ),
];

ModelSpec modelById(String id) => models.firstWhere((m) => m.id == id);
