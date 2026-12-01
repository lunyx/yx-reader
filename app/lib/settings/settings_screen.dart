import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/app_info.dart';
import '../core/cloudflare_solver.dart';
import '../core/services.dart';
import '../novel/sections.dart';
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
    final solver = ref.watch(solverSettingsProvider).value ?? const SolverSettings();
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
        const _Section('Chapter list'),
        SwitchListTile(
          title: const Text('Group chapters by section (online sources)'),
          subtitle: const Text(
              'For online sources that split their chapters into sections, such as volumes or side stories. Book folder novels are always grouped. You can change it for one novel when editing it.'),
          value: ref.watch(chapterListSettingsProvider).value?.groupOnlineBySection ?? false,
          onChanged: (v) => saveChapterListSettings(ref, ChapterListSettings(groupOnlineBySection: v)),
        ),
        const _Section('Downloads'),
        SwitchListTile(
          title: const Text('Save chapters as you read'),
          subtitle: const Text('Keeps opened chapters for offline reading'),
          value: reader.saveChaptersAsRead,
          onChanged: (v) => save(reader.copyWith(saveChaptersAsRead: v)),
        ),
        SwitchListTile(
          title: const Text('Also for novels not in your library'),
          subtitle: const Text('Chapters you open while previewing a novel you have not added. Off: they are fetched again each time. Saved ones are removed after 30 days unused.'),
          value: reader.saveChaptersOutsideLibrary,
          onChanged: reader.saveChaptersAsRead ? (v) => save(reader.copyWith(saveChaptersOutsideLibrary: v)) : null,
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
        const _Section('Network'),
        ListTile(
          title: const Text('Cloudflare solver'),
          subtitle: Text(solver.url ?? 'Off. A Byparr server that fetches pages Cloudflare blocks.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async {
            final url = await showDialog<String>(
              context: context,
              builder: (_) => _SolverDialog(initial: solver.url ?? ''),
            );
            if (url != null) {
              await saveSolverSettings(ref, SolverSettings(url: url.isEmpty ? null : url, quietWhenUnreachable: solver.quietWhenUnreachable));
            }
          },
        ),
        if (solver.url != null)
          SwitchListTile(
            title: const Text("Don't prompt while it's unreachable"),
            subtitle: const Text('Skip the web view prompt on blocked requests when the solver can\'t be reached; it is used again when it can'),
            value: solver.quietWhenUnreachable,
            onChanged: (v) => saveSolverSettings(ref, SolverSettings(url: solver.url, quietWhenUnreachable: v)),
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

/// Sets the Cloudflare solver's address, with a test against its health check.
class _SolverDialog extends StatefulWidget {
  const _SolverDialog({required this.initial});
  final String initial;

  @override
  State<_SolverDialog> createState() => _SolverDialogState();
}

class _SolverDialogState extends State<_SolverDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  String? _result;
  var _ok = false;
  var _testing = false;

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _result = null;
    });
    try {
      final what = await CloudflareSolver.check(_controller.text);
      if (mounted) {
        setState(() {
          _ok = true;
          _result = what;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _ok = false;
          _result = e is StateError ? e.message : '$e';
        });
      }
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Cloudflare solver'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('When a site blocks a request with a Cloudflare check, the page is fetched through this Byparr server instead. Only GET requests can be sent.'),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(hintText: 'http://byparr.example.com', border: OutlineInputBorder()),
          ),
          if (_result != null) ...[
            const SizedBox(height: 8),
            Text(_result!, style: TextStyle(color: _ok ? null : Theme.of(context).colorScheme.error)),
          ],
        ]),
        actions: [
          TextButton(onPressed: _testing ? null : _test, child: Text(_testing ? 'Testing…' : 'Test')),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, _controller.text.trim()), child: const Text('Save')),
        ],
      );
}
