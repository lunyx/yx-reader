import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_log.dart';
import '../core/services.dart';
import 'speech_engine.dart';

/// Where the TTS settings are stored.
const ttsSettingsKey = 'tts';

/// Microsoft's online voices offered in the settings: (id, label).
const ttsVoices = <(String, String)>[
  ('en-US-AriaNeural', 'Aria (US, female)'),
  ('en-US-GuyNeural', 'Guy (US, male)'),
  ('en-US-AvaMultilingualNeural', 'Ava (US, female, newer)'),
  ('en-US-EmmaMultilingualNeural', 'Emma (US, female, newer)'),
  ('en-US-AndrewMultilingualNeural', 'Andrew (US, male, newer)'),
  ('en-US-BrianMultilingualNeural', 'Brian (US, male, newer)'),
  ('en-GB-SoniaNeural', 'Sonia (UK, female)'),
  ('en-GB-RyanNeural', 'Ryan (UK, male)'),
];

/// TTS settings (the TTS tab of the reader settings). They apply the next time TTS starts.
class TtsSettings {
  const TtsSettings({
    this.voice = 'en-US-AriaNeural',
    this.speed = 1.0,
    this.systemVoiceOnly = false,
    this.continueChapters = true,
    this.bufferMinutes = 5,
    this.requestTimeoutSeconds = 10,
    this.fallbackWaitSeconds = 3,
    this.retrySeconds = 15,
    this.retryMaxSeconds = 30,
    this.maxRequestChars = 1000,
    this.keepPlayedMinutes = 1,
  });

  /// The online voice ([ttsVoices]).
  final String voice;

  /// 1.0 is normal; applied by the voice itself, so buffered audio is listening time.
  final double speed;

  /// Never use the online voice (no data at all): the phone's or computer's own voice only.
  final bool systemVoiceOnly;

  /// Run on into the following chapters that are already on the device.
  final bool continueChapters;

  final int bufferMinutes, requestTimeoutSeconds, fallbackWaitSeconds, retrySeconds, retryMaxSeconds, maxRequestChars;

  /// Minutes of audio already played kept, so stepping back a little needs no new request (0 to 5).
  final int keepPlayedMinutes;

  TtsTuning get tuning => TtsTuning(
        bufferAhead: Duration(minutes: bufferMinutes),
        requestTimeout: Duration(seconds: requestTimeoutSeconds),
        waitBeforeFallback: Duration(seconds: fallbackWaitSeconds),
        retryAfter: Duration(seconds: retrySeconds),
        retryAfterMax: Duration(seconds: retryMaxSeconds < retrySeconds ? retrySeconds : retryMaxSeconds),
        maxRequestChars: maxRequestChars,
        keepPlayed: Duration(minutes: keepPlayedMinutes),
      );

  TtsSettings copyWith({
    String? voice,
    double? speed,
    bool? systemVoiceOnly,
    bool? continueChapters,
    int? bufferMinutes,
    int? requestTimeoutSeconds,
    int? fallbackWaitSeconds,
    int? retrySeconds,
    int? retryMaxSeconds,
    int? maxRequestChars,
    int? keepPlayedMinutes,
  }) =>
      TtsSettings(
        voice: voice ?? this.voice,
        speed: speed ?? this.speed,
        systemVoiceOnly: systemVoiceOnly ?? this.systemVoiceOnly,
        continueChapters: continueChapters ?? this.continueChapters,
        bufferMinutes: bufferMinutes ?? this.bufferMinutes,
        requestTimeoutSeconds: requestTimeoutSeconds ?? this.requestTimeoutSeconds,
        fallbackWaitSeconds: fallbackWaitSeconds ?? this.fallbackWaitSeconds,
        retrySeconds: retrySeconds ?? this.retrySeconds,
        retryMaxSeconds: retryMaxSeconds ?? this.retryMaxSeconds,
        maxRequestChars: maxRequestChars ?? this.maxRequestChars,
        keepPlayedMinutes: keepPlayedMinutes ?? this.keepPlayedMinutes,
      );

  Map<String, Object?> toJson() => {
        'voice': voice,
        'speed': speed,
        'systemVoiceOnly': systemVoiceOnly,
        'continueChapters': continueChapters,
        'bufferMinutes': bufferMinutes,
        'requestTimeoutSeconds': requestTimeoutSeconds,
        'fallbackWaitSeconds': fallbackWaitSeconds,
        'retrySeconds': retrySeconds,
        'retryMaxSeconds': retryMaxSeconds,
        'maxRequestChars': maxRequestChars,
        'keepPlayedMinutes': keepPlayedMinutes,
      };

  static TtsSettings fromJson(Object? json) {
    if (json is! Map) return const TtsSettings();
    const d = TtsSettings();
    int i(String k, int def, int lo, int hi) => json[k] is num ? (json[k] as num).round().clamp(lo, hi) : def;
    final voice = json['voice'];
    return TtsSettings(
      voice: voice is String && ttsVoices.any((v) => v.$1 == voice) ? voice : d.voice,
      speed: json['speed'] is num ? (json['speed'] as num).toDouble().clamp(0.5, 2.0) : d.speed,
      systemVoiceOnly: json['systemVoiceOnly'] is bool ? json['systemVoiceOnly'] as bool : d.systemVoiceOnly,
      continueChapters: json['continueChapters'] is bool ? json['continueChapters'] as bool : d.continueChapters,
      bufferMinutes: i('bufferMinutes', d.bufferMinutes, 1, 60),
      requestTimeoutSeconds: i('requestTimeoutSeconds', d.requestTimeoutSeconds, 3, 30),
      fallbackWaitSeconds: i('fallbackWaitSeconds', d.fallbackWaitSeconds, 1, 15),
      retrySeconds: i('retrySeconds', d.retrySeconds, 5, 60),
      retryMaxSeconds: i('retryMaxSeconds', d.retryMaxSeconds, 5, 300),
      maxRequestChars: i('maxRequestChars', d.maxRequestChars, 200, 3000),
      keepPlayedMinutes: i('keepPlayedMinutes', d.keepPlayedMinutes, 0, 5),
    );
  }
}

final ttsSettingsProvider = StreamProvider<TtsSettings>((ref) =>
    ref.watch(servicesProvider).db.settingsDao.watchSetting(ttsSettingsKey).map(TtsSettings.fromJson));

Future<void> saveTtsSettings(WidgetRef ref, TtsSettings s) => ref.read(servicesProvider).db.settingsDao.setSetting(ttsSettingsKey, s.toJson());

/// Builds the speech engine for [TtsSettings] each time TTS starts: the system voice only, or
/// Microsoft's online voice with the system voice when it fails. Tests override it.
final speechEngineFactoryProvider = Provider<SpeechEngine Function(TtsSettings)>((ref) {
  final log = ref.read(servicesProvider).log;
  return (s) {
    final system = SystemSpeechEngine(speed: s.speed);
    if (s.systemVoiceOnly) return system;
    return EdgeSpeechEngine(
      fallback: system,
      voice: s.voice,
      speed: s.speed,
      tuning: s.tuning,
      log: (level, message) => log.add(level, LogSource.reader, message),
    );
  };
});

/// The current settings, read once (for starting TTS). Not through [ttsSettingsProvider]: an
/// unlistened provider is paused in Riverpod 3, so awaiting its future would never complete.
Future<TtsSettings> loadTtsSettings(AppServices services) async => TtsSettings.fromJson(await services.db.settingsDao.getSetting(ttsSettingsKey));
