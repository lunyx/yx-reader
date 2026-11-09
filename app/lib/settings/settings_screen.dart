import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services.dart';
import 'app_settings.dart';
import 'log_screen.dart';
import 'color_picker.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appThemeModeProvider).value ?? AppThemeMode.system;
    final reader = ref.watch(readerSettingsProvider).value ?? const ReaderSettings();
    void save(ReaderSettings s) => saveReaderSettings(ref, s);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(children: [
        const _Section('Appearance'),
        ListTile(
          title: const Text('Theme'),
          trailing: DropdownButton<AppThemeMode>(
            value: mode,
            onChanged: (m) => saveThemeMode(ref, m!),
            items: const [
              DropdownMenuItem(value: AppThemeMode.system, child: Text('System')),
              DropdownMenuItem(value: AppThemeMode.light, child: Text('Light')),
              DropdownMenuItem(value: AppThemeMode.dark, child: Text('Dark')),
              DropdownMenuItem(value: AppThemeMode.amoled, child: Text('Black (AMOLED)')),
            ],
          ),
        ),
        const _Section('Reader: display'),
        ReaderDisplaySettings(settings: reader, onChanged: save),
        const _Section('Reader: behavior'),
        ReaderBehaviorSettings(settings: reader, onChanged: save),
        const _Section('Downloads'),
        SwitchListTile(
          title: const Text('Save chapters as you read'),
          subtitle: const Text('Keeps opened chapters for offline reading'),
          value: reader.saveChaptersAsRead,
          onChanged: (v) => save(reader.copyWith(saveChaptersAsRead: v)),
        ),
        // Debugging always stays last.
        const _Section('Debugging'),
        ListenableBuilder(
          listenable: ref.watch(servicesProvider).log,
          builder: (context, _) {
            final log = ref.read(servicesProvider).log;
            return SwitchListTile(
              title: const Text('Debug logging'),
              subtitle: const Text('Detailed log until the app restarts'),
              value: log.debugEnabled,
              onChanged: (v) => log.debugEnabled = v,
            );
          },
        ),
        ListTile(
          title: const Text('View log'),
          subtitle: const Text('Filter, copy, share or save'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const LogScreen())),
        ),
      ]),
    );
  }
}

/// Reader settings in two tabs, Display and Behavior: the reader's quick panel.
class ReaderSettingsTabs extends StatelessWidget {
  const ReaderSettingsTabs({super.key, required this.settings, required this.onChanged});
  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onChanged;

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Column(children: [
          const TabBar(tabs: [Tab(text: 'Display'), Tab(text: 'Behavior')]),
          Expanded(
            child: TabBarView(children: [
              ListView(children: [ReaderDisplaySettings(settings: settings, onChanged: onChanged)]),
              ListView(children: [ReaderBehaviorSettings(settings: settings, onChanged: onChanged)]),
            ]),
          ),
        ]),
      );
}

/// How the text looks: colors, font, spacing, what's shown on screen.
class ReaderDisplaySettings extends StatelessWidget {
  const ReaderDisplaySettings({super.key, required this.settings, required this.onChanged});
  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = settings;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in ReaderTheme.values)
            ChoiceChip(
              label: Text(t.label),
              selected: s.background == t.background && s.text == t.text,
              onSelected: (_) => onChanged(s.copyWith(background: t.background, text: t.text)),
              avatar: CircleAvatar(backgroundColor: t.background, child: Text('A', style: TextStyle(color: t.text, fontSize: 12))),
            ),
        ]),
      ),
      _ColorTile(
        label: 'Background',
        color: s.background,
        onTap: () async {
          final c = await pickColor(context, title: 'Background color', initial: s.background, against: s.text, isBackground: true);
          if (c != null) onChanged(s.copyWith(background: c));
        },
      ),
      _ColorTile(
        label: 'Text',
        color: s.text,
        trailingNote: 'Contrast ${contrastRatio(s.background, s.text).toStringAsFixed(1)}:1',
        onTap: () async {
          final c = await pickColor(context, title: 'Text color', initial: s.text, against: s.background, isBackground: false);
          if (c != null) onChanged(s.copyWith(text: c));
        },
      ),
      _Slider('Font size', s.fontSize, 12, 32, (v) => onChanged(s.copyWith(fontSize: v)), divisions: 20),
      _Slider('Line height', s.lineHeight, 1.1, 2.4, (v) => onChanged(s.copyWith(lineHeight: v)), divisions: 13),
      _Slider('Paragraph spacing', s.paragraphSpacing, 0, 2, (v) => onChanged(s.copyWith(paragraphSpacing: v)), divisions: 8),
      _Slider('Side margins', s.horizontalPadding, 0, 64, (v) => onChanged(s.copyWith(horizontalPadding: v)), divisions: 16),
      _Slider('Top and bottom margins', s.verticalPadding, 0, 96, (v) => onChanged(s.copyWith(verticalPadding: v)), divisions: 12),
      SwitchListTile(title: const Text('Serif font'), value: s.serif, onChanged: (v) => onChanged(s.copyWith(serif: v))),
      SwitchListTile(title: const Text('Justify text'), value: s.justify, onChanged: (v) => onChanged(s.copyWith(justify: v))),
      SwitchListTile(
        title: const Text('Fullscreen'),
        subtitle: const Text('Hide status and navigation bars. Off keeps text clear of them and of camera cutouts.'),
        value: s.fullscreen,
        onChanged: (v) => onChanged(s.copyWith(fullscreen: v)),
      ),
      SwitchListTile(
        title: const Text('Show chapter progress'),
        value: s.showProgress,
        onChanged: (v) => onChanged(s.copyWith(showProgress: v)),
      ),
    ]);
  }
}

/// How the reader behaves: scrolling and paging.
class ReaderBehaviorSettings extends StatelessWidget {
  const ReaderBehaviorSettings({super.key, required this.settings, required this.onChanged});
  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = settings;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SwitchListTile(
        title: const Text('Disable scrolling'),
        subtitle: const Text('Only tapping the sides moves the text'),
        value: s.disableScrolling,
        onChanged: (v) => onChanged(s.copyWith(disableScrolling: v)),
      ),
    ]);
  }
}

class _ColorTile extends StatelessWidget {
  const _ColorTile({required this.label, required this.color, required this.onTap, this.trailingNote});
  final String label;
  final Color color;
  final VoidCallback onTap;
  final String? trailingNote;
  @override
  Widget build(BuildContext context) => ListTile(
        title: Text(label),
        subtitle: trailingNote == null ? null : Text(trailingNote!),
        onTap: onTap,
        trailing: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: Theme.of(context).dividerColor)),
        ),
      );
}

class _Slider extends StatelessWidget {
  const _Slider(this.label, this.value, this.min, this.max, this.onChanged, {this.divisions});
  final String label;
  final double value, min, max;
  final ValueChanged<double> onChanged;
  final int? divisions;
  @override
  Widget build(BuildContext context) => ListTile(
        title: Text(label),
        subtitle: Slider(value: value.clamp(min, max), min: min, max: max, divisions: divisions, label: value.toStringAsFixed(1), onChanged: onChanged),
      );
}

class _Section extends StatelessWidget {
  const _Section(this.title);
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
      );
}
