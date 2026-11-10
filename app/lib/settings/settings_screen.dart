import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/app_info.dart';
import '../core/services.dart';
import 'app_settings.dart';

/// Choices for how often to check automatically, in hours (0: off).
const _intervals = [0, 1, 3, 6, 12, 24];

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appThemeModeProvider).value ?? AppThemeMode.system;
    final reader = ref.watch(readerSettingsProvider).value ?? const ReaderSettings();
    final updates = ref.watch(updateSettingsProvider).value ?? const UpdateSettings();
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
        const _Section('Downloads'),
        SwitchListTile(
          title: const Text('Save chapters as you read'),
          subtitle: const Text('Keeps opened chapters for offline reading'),
          value: reader.saveChaptersAsRead,
          onChanged: (v) => save(reader.copyWith(saveChaptersAsRead: v)),
        ),
        ListTile(
          title: const Text('Storage'),
          subtitle: const Text('Space used, limits and cleanup'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/settings/storage'),
        ),
        const _Section('Library updates'),
        ListTile(
          title: const Text('Check for new chapters automatically'),
          subtitle: const Text('When you open the app or come back to it, if the last check is older than this'),
          trailing: DropdownButton<int>(
            value: _intervals.contains(updates.intervalHours) ? updates.intervalHours : 0,
            onChanged: (h) => saveUpdateSettings(ref, updates.copyWith(intervalHours: h)),
            items: [
              for (final h in _intervals)
                DropdownMenuItem(value: h, child: Text(h == 0 ? 'Off' : (h == 1 ? 'Every hour' : 'Every $h hours'))),
            ],
          ),
        ),
        SwitchListTile(
          title: const Text('Download new chapters'),
          subtitle: const Text('For novels you\'ve started; locked chapters are skipped'),
          value: updates.autoDownload,
          onChanged: (v) => saveUpdateSettings(ref, updates.copyWith(autoDownload: v)),
        ),
        SwitchListTile(
          title: const Text('Skip completed novels'),
          subtitle: const Text('Novels their source marks as finished are not checked'),
          value: updates.skipCompleted,
          onChanged: (v) => saveUpdateSettings(ref, updates.copyWith(skipCompleted: v)),
        ),
        SwitchListTile(
          title: const Text('Skip novels you haven\'t started'),
          subtitle: const Text('Only novels with a chapter read or opened are checked'),
          value: updates.skipNotStarted,
          onChanged: (v) => saveUpdateSettings(ref, updates.copyWith(skipNotStarted: v)),
        ),
        const _Section('About'),
        ListTile(
          title: const Text('yx reader'),
          subtitle: Text('Version $appVersionLabel'),
        ),
        ListTile(
          title: const Text('Open-source licenses'),
          subtitle: const Text('Third-party code included in the app'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => showLicensePage(context: context, applicationName: 'yx reader', applicationVersion: appVersionLabel),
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
          onTap: () => context.push('/settings/log'),
        ),
      ]),
    );
  }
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
