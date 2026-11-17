import 'package:sherpa_onnx/sherpa_onnx.dart';

/// How much a Piper (VITS) voice varies and how fast it talks.
class Tuning {
  const Tuning({this.noise = 0.667, this.noiseW = 0.8, this.length = 1.0});

  /// Randomness of the voice (more is livelier, and rougher).
  final double noise;

  /// Randomness of the timing of sounds.
  final double noiseW;

  /// Above 1 slower, below 1 faster.
  final double length;
}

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

  OfflineTtsModelConfig config(String dir, int threads, {Tuning tuning = const Tuning()}) {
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
        final file = archive.replaceFirst('vits-piper-', '');
        return OfflineTtsModelConfig(
          vits: OfflineTtsVitsModelConfig(
            model: '$dir/$file.onnx',
            tokens: '$dir/tokens.txt',
            dataDir: '$dir/espeak-ng-data',
            noiseScale: tuning.noise,
            noiseScaleW: tuning.noiseW,
            lengthScale: tuning.length,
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

/// Piper voices: (language and voice, quality, download MB, highest voice number).
const _piperVoices = <(String, String, int, int)>[
  ('en_US-lessac', 'medium', 64, 0),
  ('en_US-lessac', 'high', 110, 0),
  ('en_US-ryan', 'medium', 64, 0),
  ('en_US-ryan', 'high', 110, 0),
  ('en_US-amy', 'medium', 64, 0),
  ('en_US-hfc_female', 'medium', 64, 0),
  ('en_US-hfc_male', 'medium', 64, 0),
  ('en_US-joe', 'medium', 64, 0),
  ('en_US-john', 'medium', 64, 0),
  ('en_US-kristin', 'medium', 64, 0),
  ('en_US-norman', 'medium', 64, 0),
  ('en_US-libritts_r', 'medium', 78, 50),
  ('en_GB-alan', 'medium', 64, 0),
  ('en_GB-jenny_dioco', 'medium', 64, 0),
  ('en_GB-cori', 'high', 110, 0),
  ('en_GB-northern_english_male', 'medium', 64, 0),
];

/// The Piper voices, each its own downloadable model.
final piperModels = <ModelSpec>[
  for (final (voice, quality, mb, maxVoice) in _piperVoices)
    ModelSpec(
      id: 'piper-$voice-$quality',
      title: 'Piper ${voice.split('-')[1].replaceAll('_', ' ')} (${voice.startsWith('en_GB') ? 'British, ' : ''}$quality)',
      archive: 'vits-piper-$voice-$quality',
      mb: mb,
      license: 'each voice has its own terms',
      voice: 'voice 0',
      sid: 0,
      maxVoice: maxVoice,
      family: 'piper',
    ),
];

final allModels = <ModelSpec>[...models, ...piperModels];

ModelSpec modelById(String id) => allModels.firstWhere((m) => m.id == id);
