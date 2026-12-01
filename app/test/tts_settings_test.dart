import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/tts/tts_settings.dart';

void main() {
  test('defaults: Aria, normal speed, online voice, continue, 5 minutes buffered', () {
    const s = TtsSettings();
    expect((s.voice, s.speed, s.systemVoiceOnly, s.continueChapters, s.bufferMinutes), ('en-US-AriaNeural', 1.0, false, true, 5));
    expect(TtsSettings.fromJson(null).toJson(), s.toJson());
    expect(TtsSettings.fromJson('junk').toJson(), s.toJson());
  });

  test('saved and read back unchanged', () {
    const s = TtsSettings(
        voice: 'en-GB-RyanNeural', speed: 1.25, systemVoiceOnly: true, continueChapters: false, bufferMinutes: 20,
        requestTimeoutSeconds: 8, fallbackWaitSeconds: 5, retrySeconds: 20, retryMaxSeconds: 120, maxRequestChars: 1500);
    expect(TtsSettings.fromJson(s.toJson()).toJson(), s.toJson());
  });

  test('values out of range are clamped, an unknown voice falls back to the default', () {
    final s = TtsSettings.fromJson({'voice': 'xx-Nobody', 'speed': 9, 'bufferMinutes': 0, 'maxRequestChars': 100000, 'retrySeconds': 'soon'});
    expect(s.voice, 'en-US-AriaNeural');
    expect(s.speed, 2.0);
    expect(s.bufferMinutes, 1);
    expect(s.maxRequestChars, 3000);
    expect(s.retrySeconds, 15);
  });

  test('the engine timings follow the settings; the longest retry wait is never below the first', () {
    final t = const TtsSettings(bufferMinutes: 12, requestTimeoutSeconds: 7, retrySeconds: 40, retryMaxSeconds: 10).tuning;
    expect(t.bufferAhead, const Duration(minutes: 12));
    expect(t.requestTimeout, const Duration(seconds: 7));
    expect(t.retryAfter, const Duration(seconds: 40));
    expect(t.retryAfterMax, const Duration(seconds: 40));
  });
}
