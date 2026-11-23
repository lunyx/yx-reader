import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';

import '../settings/app_settings.dart';
import '../settings/color_picker.dart';
import '../tts/tts_settings_tab.dart';

/// Reader settings in tabs, Display, Behavior and TTS: the reader's quick panel.
class ReaderSettingsTabs extends StatelessWidget {
  const ReaderSettingsTabs({super.key, required this.settings, required this.onChanged, this.novelId, this.novelName});
  final ReaderSettings settings;
  final ValueChanged<ReaderSettings> onChanged;

  /// The novel open in the reader (for its TTS pronunciations).
  final String? novelId;
  final String? novelName;

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Column(children: [
          const TabBar(tabs: [Tab(text: 'Display'), Tab(text: 'Behavior'), Tab(text: 'TTS')]),
          Expanded(
            child: TabBarView(children: [
              ListView(children: [ReaderDisplaySettings(settings: settings, onChanged: onChanged)]),
              ListView(children: [ReaderBehaviorSettings(settings: settings, onChanged: onChanged)]),
              TtsSettingsTab(novelId: novelId, novelName: novelName),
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
              selected: s.theme == t,
              // Selecting a preset clears color overrides.
              onSelected: (_) => onChanged(s.copyWith(theme: t, presetBackground: true, presetText: true, automaticAccent: true)),
              avatar: CircleAvatar(backgroundColor: t.background, child: Text('A', style: TextStyle(color: t.text, fontSize: 12))),
            ),
        ]),
      ),
      _ColorTile(
        label: 'Background',
        color: s.background,
        trailingNote: s.customBackground == null ? 'From ${s.theme.label}' : 'Custom',
        onReset: s.customBackground == null ? null : () => onChanged(s.copyWith(presetBackground: true)),
        resetTooltip: '${s.theme.label} color',
        onTap: () async {
          final c = await pickColor(context, title: 'Background color', initial: s.background, against: s.text, isBackground: true);
          if (c != null) onChanged(s.copyWith(customBackground: c));
        },
      ),
      _ColorTile(
        label: 'Text',
        color: s.text,
        trailingNote: '${s.customText == null ? 'From ${s.theme.label}' : 'Custom'} · contrast ${contrastRatio(s.background, s.text).toStringAsFixed(1)}:1',
        onReset: s.customText == null ? null : () => onChanged(s.copyWith(presetText: true)),
        resetTooltip: '${s.theme.label} color',
        onTap: () async {
          final c = await pickColor(context, title: 'Text color', initial: s.text, against: s.background, isBackground: false);
          if (c != null) onChanged(s.copyWith(customText: c));
        },
      ),
      _ColorTile(
        label: 'Accent',
        color: s.accent,
        trailingNote: 'Note markers and search highlights · ${s.accentColor == null ? 'automatic' : 'custom'} · contrast ${contrastRatio(s.background, s.accent).toStringAsFixed(1)}:1',
        onTap: () async {
          final c = await pickColor(context, title: 'Accent color', initial: s.accent, against: s.background, isBackground: false);
          if (c != null) onChanged(s.copyWith(accentColor: c));
        },
        onReset: s.accentColor == null ? null : () => onChanged(s.copyWith(automaticAccent: true)),
        resetTooltip: 'Automatic',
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
      SwitchListTile(
        title: const Text('Hide notes shown in popups'),
        subtitle: const Text('Tap a note marker like [1] to read the note. Off also keeps notes at the end of the chapter.'),
        value: s.hideNotes,
        onChanged: (v) => onChanged(s.copyWith(hideNotes: v)),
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
      ListTile(
        key: const ValueKey('shortcuts'),
        title: const Text('Shortcuts'),
        subtitle: const Text('Turn pages with keys and buttons while the controls are hidden'),
        onTap: () => onChanged(s.copyWith(shortcuts: !s.shortcuts)),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(
            key: const ValueKey('shortcuts-info'),
            icon: const Icon(Icons.info_outline),
            tooltip: 'Show the shortcuts',
            onPressed: () => showShortcuts(context),
          ),
          Switch(value: s.shortcuts, onChanged: (v) => onChanged(s.copyWith(shortcuts: v))),
        ]),
      ),
      ListTile(
        title: const Text('Images'),
        subtitle: const Text('In chapters, for every source. Long-press an image to enlarge it.'),
        trailing: DropdownButton<ImageMode>(
          key: const ValueKey('image-mode'),
          value: s.imageMode,
          onChanged: (m) => onChanged(s.copyWith(imageMode: m)),
          items: [for (final m in ImageMode.values) DropdownMenuItem(value: m, child: Text(m.label))],
        ),
      ),
    ]);
  }
}

class _ColorTile extends StatelessWidget {
  const _ColorTile({required this.label, required this.color, required this.onTap, this.trailingNote, this.onReset, this.resetTooltip = 'Default'});
  final String label;
  final Color color;
  final VoidCallback onTap;
  final String? trailingNote;

  /// Shown as a reset button when set (back to the default or automatic color).
  final VoidCallback? onReset;
  final String resetTooltip;
  @override
  Widget build(BuildContext context) => ListTile(
        title: Text(label),
        subtitle: trailingNote == null ? null : Text(trailingNote!),
        onTap: onTap,
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (onReset != null) IconButton(icon: const Icon(Icons.restart_alt), tooltip: resetTooltip, onPressed: onReset),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: Theme.of(context).dividerColor)),
          ),
        ]),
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

/// One kind of input and what it does.
typedef ShortcutGroup = ({String input, List<(String, String)> rows});

/// The shortcuts that apply on [platform]: the volume buttons only on Android,
/// the mouse on computers, the keyboard everywhere (a Bluetooth page turner is a keyboard).
List<ShortcutGroup> shortcutGroups(TargetPlatform platform) {
  final computer = platform == TargetPlatform.windows || platform == TargetPlatform.linux || platform == TargetPlatform.macOS;
  return [
    if (platform == TargetPlatform.android)
      (input: 'Volume buttons', rows: [('Volume down', 'Next page'), ('Volume up', 'Previous page')]),
    (
      input: platform == TargetPlatform.android || platform == TargetPlatform.iOS ? 'Keyboard or page turner' : 'Keyboard',
      rows: [
        ('Right, Down, Page Down, Space', 'Next page'),
        ('Left, Up, Page Up, Shift+Space', 'Previous page'),
      ],
    ),
    if (computer)
      (input: 'Mouse', rows: [('Wheel down, forward button', 'Next page'), ('Wheel up, back button', 'Previous page')]),
  ];
}

/// The shortcut list, for this platform.
Future<void> showShortcuts(BuildContext context) => showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Shortcuts'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final g in shortcutGroups(defaultTargetPlatform)) ...[
              Padding(padding: const EdgeInsets.only(top: 8, bottom: 4), child: Text(g.input, style: Theme.of(c).textTheme.titleSmall)),
              for (final (keys, action) in g.rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(flex: 3, child: Text(keys)),
                    Expanded(flex: 2, child: Text(action, textAlign: TextAlign.end)),
                  ]),
                ),
            ],
            const SizedBox(height: 12),
            Text('They work only while the controls are hidden: not with the top and bottom bars showing, a search open, or a note or menu on top.',
                style: Theme.of(c).textTheme.bodySmall),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close'))],
      ),
    );
