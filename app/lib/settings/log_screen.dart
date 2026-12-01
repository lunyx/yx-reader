import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/app_info.dart';
import '../core/app_log.dart';
import '../core/services.dart';

/// Log viewer: filter, search, copy, share or save.
class LogScreen extends ConsumerStatefulWidget {
  const LogScreen({super.key});
  @override
  ConsumerState<LogScreen> createState() => _LogScreenState();
}

class _LogScreenState extends ConsumerState<LogScreen> {
  LogSource? _source;
  var _problemsOnly = false;
  var _query = '';

  AppLog get _log => ref.read(servicesProvider).log;

  String get _fileName => 'yx-reader-log-${DateTime.now().toIso8601String().substring(0, 19).replaceAll(':', '-')}.txt';

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _log.export(appVersion: appVersion)));
    _toast('Log copied');
  }

  Future<void> _share() async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$_fileName');
    await file.writeAsString(_log.export(appVersion: appVersion));
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'text/plain')], subject: 'yx reader log'));
  }

  Future<void> _saveAs() async {
    final location = await getSaveLocation(suggestedName: _fileName, acceptedTypeGroups: const [XTypeGroup(label: 'Text', extensions: ['txt'])]);
    if (location == null) return;
    await File(location.path).writeAsString(_log.export(appVersion: appVersion));
    _toast('Saved to ${location.path}');
  }

  static bool get _canShareFiles => !Platform.isLinux;
  static bool get _canSaveAs => Platform.isWindows || Platform.isMacOS || Platform.isLinux;

  @override
  Widget build(BuildContext context) {
    final log = ref.watch(servicesProvider).log;
    return ListenableBuilder(
      listenable: log,
      builder: (context, _) {
        final q = _query.toLowerCase();
        final entries = log.entries.reversed.where((e) =>
            (_source == null || e.source == _source) &&
            (!_problemsOnly || e.level.index >= LogLevel.warn.index) &&
            (q.isEmpty || e.message.toLowerCase().contains(q) || (e.details?.toLowerCase().contains(q) ?? false))).toList();
        return Scaffold(
          appBar: AppBar(
            title: const Text('Log'),
            actions: [
              IconButton(icon: const Icon(Icons.copy), tooltip: 'Copy', onPressed: _copy),
              if (_canShareFiles) IconButton(icon: const Icon(Icons.share), tooltip: 'Share as file', onPressed: _share),
              if (_canSaveAs) IconButton(icon: const Icon(Icons.save_alt), tooltip: 'Save as…', onPressed: _saveAs),
              PopupMenuButton<String>(
                onSelected: (_) => log.clear(),
                itemBuilder: (_) => const [PopupMenuItem(value: 'clear', child: Text('Clear log'))],
              ),
            ],
          ),
          body: Column(children: [
            SwitchListTile(
              title: const Text('Debug logging'),
              subtitle: Text(log.debugEnabled ? 'Recording everything until the app restarts' : 'Off: only warnings, errors and app events are kept'),
              value: log.debugEnabled,
              onChanged: (v) => log.debugEnabled = v,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: TextField(
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search', isDense: true, border: OutlineInputBorder()),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                FilterChip(label: const Text('Problems'), selected: _problemsOnly, onSelected: (v) => setState(() => _problemsOnly = v)),
                const SizedBox(width: 8),
                for (final s in LogSource.values) ...[
                  ChoiceChip(label: Text(s.name), selected: _source == s, onSelected: (v) => setState(() => _source = v ? s : null)),
                  const SizedBox(width: 6),
                ],
              ]),
            ),
            const Divider(height: 1),
            Expanded(
              child: entries.isEmpty
                  ? const Center(child: Text('No entries'))
                  : ListView.separated(
                      itemCount: entries.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) => _EntryTile(entries[i]),
                    ),
            ),
          ]),
        );
      },
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile(this.e);
  final LogEntry e;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = switch (e.level) {
      LogLevel.error => scheme.error,
      LogLevel.warn => Colors.orange,
      LogLevel.info => scheme.primary,
      LogLevel.debug => scheme.onSurfaceVariant,
    };
    final mono = Theme.of(context).textTheme.bodySmall?.copyWith(fontFamily: 'monospace');
    return ExpansionTile(
      dense: true,
      leading: Icon(switch (e.level) {
        LogLevel.error => Icons.error_outline,
        LogLevel.warn => Icons.warning_amber,
        LogLevel.info => Icons.info_outline,
        LogLevel.debug => Icons.circle_outlined,
      }, color: color, size: 18),
      title: Text(e.message, maxLines: 3, overflow: TextOverflow.ellipsis, style: mono),
      subtitle: Text('${e.time.toIso8601String().substring(11, 23)} · ${e.source.name}', style: mono),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [SelectableText([e.message, ?e.details].join('\n\n'), style: mono)],
    );
  }
}
