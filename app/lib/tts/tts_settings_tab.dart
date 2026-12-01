import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'pronunciations.dart';
import 'pronunciations_screen.dart';
import 'tts_settings.dart';

/// The TTS tab of the reader settings. Changes apply the next time TTS starts.
class TtsSettingsTab extends ConsumerWidget {
  const TtsSettingsTab({super.key, this.novelId, this.novelName});

  /// The novel open in the reader, for its own pronunciations.
  final String? novelId;
  final String? novelName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(ttsSettingsProvider).value ?? const TtsSettings();
    void save(TtsSettings v) => saveTtsSettings(ref, v);
    final online = !s.systemVoiceOnly;
    return ListView(children: [
      SwitchListTile(
        key: const ValueKey('tts-system-only'),
        title: const Text('Use system voice only'),
        subtitle: const Text("Never uses data: the device's own voice, not the online one"),
        value: s.systemVoiceOnly,
        onChanged: (v) => save(s.copyWith(systemVoiceOnly: v)),
      ),
      ListTile(
        enabled: online,
        title: const Text('Voice'),
        subtitle: const Text("Microsoft's online voices; the system voice fills in when they can't be reached"),
        trailing: DropdownButton<String>(
          key: const ValueKey('tts-voice'),
          value: s.voice,
          onChanged: online ? (v) => save(s.copyWith(voice: v)) : null,
          items: [for (final (id, label) in ttsVoices) DropdownMenuItem(value: id, child: Text(label))],
        ),
      ),
      _NumberSlider(
        label: 'Speed',
        value: s.speed,
        min: 0.5,
        max: 2.0,
        divisions: 30,
        format: (v) => '${v.toStringAsFixed(2)}×',
        onChanged: (v) => save(s.copyWith(speed: double.parse(v.toStringAsFixed(2)))),
      ),
      SwitchListTile(
        key: const ValueKey('tts-continue'),
        title: const Text('Continue into the next chapter'),
        subtitle: const Text('Only chapters already on the device (downloaded or loaded); a chapter is never fetched for TTS'),
        value: s.continueChapters,
        onChanged: (v) => save(s.copyWith(continueChapters: v)),
      ),
      if (novelId != null)
        ListTile(
          key: const ValueKey('tts-pronunciations-novel'),
          leading: const Icon(Icons.record_voice_over_outlined),
          title: const Text('Pronunciations: this novel'),
          subtitle: Text(_count(ref.watch(novelPronunciationsProvider(novelId!)).value?.length ?? 0, 'Names said differently in this novel')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PronunciationsScreen(novelId: novelId, novelName: novelName))),
        ),
      ListTile(
        key: const ValueKey('tts-pronunciations-global'),
        leading: const Icon(Icons.public),
        title: const Text('Pronunciations: all novels'),
        subtitle: Text(_count(ref.watch(globalPronunciationsProvider).value?.length ?? 0, "Words said differently everywhere; a novel's own list overrides them")),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PronunciationsScreen())),
      ),
      ExpansionTile(
        key: const ValueKey('tts-advanced'),
        title: const Text('Advanced'),
        subtitle: const Text('How the online voice buffers and retries'),
        children: [
          _NumberSlider(
            label: 'Buffer ahead',
            help: 'Audio kept ready, to ride out places without signal',
            enabled: online,
            value: s.bufferMinutes.toDouble(),
            min: 1,
            max: 60,
            divisions: 59,
            format: (v) => '${v.round()} min',
            onChanged: (v) => save(s.copyWith(bufferMinutes: v.round())),
          ),
          _NumberSlider(
            label: 'Stalled request limit',
            help: 'A request that receives nothing for this long is dropped and tried again',
            enabled: online,
            value: s.requestTimeoutSeconds.toDouble(),
            min: 3,
            max: 30,
            divisions: 27,
            format: (v) => '${v.round()} s',
            onChanged: (v) => save(s.copyWith(requestTimeoutSeconds: v.round())),
          ),
          _NumberSlider(
            label: 'Wait before the system voice',
            help: 'How late the next part may be before the system voice reads it',
            enabled: online,
            value: s.fallbackWaitSeconds.toDouble(),
            min: 1,
            max: 15,
            divisions: 14,
            format: (v) => '${v.round()} s',
            onChanged: (v) => save(s.copyWith(fallbackWaitSeconds: v.round())),
          ),
          _NumberSlider(
            label: 'Retry after',
            help: 'The wait after a failed request; it doubles up to the longest wait',
            enabled: online,
            value: s.retrySeconds.toDouble(),
            min: 5,
            max: 60,
            divisions: 11,
            format: (v) => '${v.round()} s',
            onChanged: (v) => save(s.copyWith(retrySeconds: v.round())),
          ),
          _NumberSlider(
            label: 'Longest retry wait',
            enabled: online,
            value: s.retryMaxSeconds.toDouble(),
            min: 5,
            max: 300,
            divisions: 59,
            format: (v) => '${v.round()} s',
            onChanged: (v) => save(s.copyWith(retryMaxSeconds: v.round())),
          ),
          _NumberSlider(
            label: 'Characters per request',
            help: 'Short paragraphs are sent together up to this',
            enabled: online,
            value: s.maxRequestChars.toDouble(),
            min: 200,
            max: 3000,
            divisions: 28,
            format: (v) => '${v.round()}',
            onChanged: (v) => save(s.copyWith(maxRequestChars: v.round())),
          ),
          _NumberSlider(
            label: 'Keep played audio',
            help: 'So stepping back a little needs no new request',
            enabled: online,
            value: s.keepPlayedMinutes.toDouble(),
            min: 0,
            max: 5,
            divisions: 5,
            format: (v) => '${v.round()} min',
            onChanged: (v) => save(s.copyWith(keepPlayedMinutes: v.round())),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextButton(
                key: const ValueKey('tts-advanced-reset'),
                onPressed: () => save(const TtsSettings().copyWith(voice: s.voice, speed: s.speed, systemVoiceOnly: s.systemVoiceOnly, continueChapters: s.continueChapters)),
                child: const Text('Reset to defaults'),
              ),
            ),
          ),
        ],
      ),
      const ListTile(dense: true, title: Text('Changes apply the next time TTS starts.')),
    ]);
  }
}

String _count(int n, String empty) => n == 0 ? empty : '$n ${n == 1 ? 'entry' : 'entries'}';

class _NumberSlider extends StatelessWidget {
  const _NumberSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.format,
    required this.onChanged,
    this.help,
    this.enabled = true,
  });
  final String label;
  final String? help;
  final double value, min, max;
  final int divisions;
  final String Function(double) format;
  final ValueChanged<double> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) => ListTile(
        enabled: enabled,
        title: Row(children: [Expanded(child: Text(label)), Text(format(value))]),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (help != null) Text(help!),
          Slider(value: value.clamp(min, max), min: min, max: max, divisions: divisions, label: format(value), onChanged: enabled ? onChanged : null),
        ]),
      );
}
