import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:storage/storage.dart';

import '../core/services.dart';
import '../core/storage_manager.dart';
import '../router.dart';

/// "1.2 MB" style sizes.
String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB'];
  var v = bytes / 1024;
  var u = 0;
  while (v >= 1024 && u < units.length - 1) {
    v /= 1024;
    u++;
  }
  return '${v < 10 ? v.toStringAsFixed(1) : v.round()} ${units[u]}';
}

const _limitChoices = <int?>[null, 100, 250, 500, 1024, 2048];

/// Settings > Storage: what uses space and ways to free it.
class StorageScreen extends ConsumerStatefulWidget {
  const StorageScreen({super.key});

  @override
  ConsumerState<StorageScreen> createState() => _StorageScreenState();
}

class _StorageScreenState extends ConsumerState<StorageScreen> {
  StorageUsage? _usage;
  List<NovelDownloadUsage> _novels = const [];
  int? _limitMb;
  var _busy = false;

  StorageManager get _storage => ref.read(servicesProvider).storage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final usage = await _storage.usage();
    final novels = await ref.read(servicesProvider).db.downloadsDao.usageByNovel();
    final limit = await _storage.savedLimitMb();
    if (!mounted) return;
    setState(() {
      _usage = usage;
      _novels = novels;
      _limitMb = limit;
    });
  }

  /// Runs [action] after confirming, then reports and refreshes.
  Future<void> _run(String title, String body, String button, Future<String> Function() action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(button)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await action();
      messenger.showSnackBar(SnackBar(content: Text(result)));
    } finally {
      if (mounted) setState(() => _busy = false);
      await _load();
    }
  }

  String _chapters(int n) => '$n chapter${n == 1 ? '' : 's'}';

  @override
  Widget build(BuildContext context) {
    final u = _usage;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Storage'),
        bottom: _busy ? const PreferredSize(preferredSize: Size.fromHeight(4), child: LinearProgressIndicator()) : null,
      ),
      body: u == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(children: [
                ListTile(
                  title: Text('${formatBytes(u.totalBytes)} used', style: Theme.of(context).textTheme.titleLarge),
                  subtitle: const Text('Chapters, covers and the library database'),
                ),
                const _Section('Chapters'),
                ListTile(
                  title: const Text('Downloaded'),
                  subtitle: Text('${_chapters(u.downloadedChapters)} · never removed automatically'),
                  trailing: Text(formatBytes(u.downloadedBytes)),
                ),
                ListTile(
                  title: const Text('Saved as you read'),
                  subtitle: Text(_chapters(u.savedChapters)),
                  trailing: Text(formatBytes(u.savedBytes)),
                ),
                ListTile(
                  title: const Text('Limit for saved chapters'),
                  subtitle: const Text('Over the limit, the oldest saved chapters are removed first'),
                  trailing: DropdownButton<int?>(
                    value: _limitChoices.contains(_limitMb) ? _limitMb : null,
                    onChanged: _busy
                        ? null
                        : (mb) async {
                            setState(() => _busy = true);
                            final removed = await _storage.setSavedLimitMb(mb);
                            if (mounted) setState(() => _busy = false);
                            await _load();
                            if (removed > 0 && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Removed $removed saved chapters')));
                            }
                          },
                    items: [
                      for (final mb in _limitChoices)
                        DropdownMenuItem(value: mb, child: Text(mb == null ? 'No limit' : formatBytes(mb * 1024 * 1024))),
                    ],
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.delete_sweep_outlined),
                  title: const Text('Delete saved chapters'),
                  subtitle: const Text('Downloads are kept'),
                  enabled: !_busy && u.savedChapters > 0,
                  onTap: () => _run(
                    'Delete saved chapters?',
                    'Deletes ${_chapters(u.savedChapters)} saved as you read (${formatBytes(u.savedBytes)}). They are fetched again when you open them.',
                    'Delete',
                    () async => 'Deleted ${_chapters(await _storage.deleteSavedChapters())}',
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.done_all),
                  title: const Text('Delete read chapters'),
                  subtitle: const Text('Downloaded and saved copies of chapters marked read'),
                  enabled: !_busy && u.downloadedChapters + u.savedChapters > 0,
                  onTap: () => _run(
                    'Delete read chapters?',
                    'Deletes the downloaded and saved copies of every chapter marked read, in all novels.',
                    'Delete',
                    () async => 'Deleted ${_chapters(await _storage.deleteReadChapters())}',
                  ),
                ),
                const _Section('Other'),
                ListTile(
                  leading: const Icon(Icons.image_outlined),
                  title: const Text('Cover cache'),
                  subtitle: const Text('Tap to clear; covers download again when shown'),
                  trailing: Text(formatBytes(u.coverBytes)),
                  enabled: !_busy && u.coverBytes > 0,
                  onTap: () => _run('Clear cover cache?', 'Covers are downloaded again the next time they are shown.', 'Clear',
                      () async {
                    await ref.read(servicesProvider).covers.clear();
                    return 'Cover cache cleared';
                  }),
                ),
                ListTile(
                  leading: const Icon(Icons.storage_outlined),
                  title: const Text('Library database'),
                  subtitle: const Text('Novels, chapter lists, reading progress and settings'),
                  trailing: Text(formatBytes(u.databaseBytes)),
                ),
                if (_novels.isNotEmpty) ...[
                  const _Section('Chapters by novel'),
                  for (final n in _novels)
                    ListTile(
                      title: Text(n.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(n.manualChapters == n.chapters
                          ? '${_chapters(n.chapters)} downloaded'
                          : n.manualChapters == 0
                              ? '${_chapters(n.chapters)} saved'
                              : '${n.manualChapters} downloaded, ${n.chapters - n.manualChapters} saved'),
                      trailing: Text(formatBytes(n.bytes)),
                      enabled: !_busy,
                      onTap: () => _novelActions(n),
                    ),
                ],
                const SizedBox(height: 24),
              ]),
            ),
    );
  }

  Future<void> _novelActions(NovelDownloadUsage n) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(n.name, maxLines: 2, overflow: TextOverflow.ellipsis), subtitle: Text(formatBytes(n.bytes))),
          ListTile(leading: const Icon(Icons.menu_book_outlined), title: const Text('Open novel'), onTap: () => Navigator.pop(c, 'open')),
          ListTile(
              leading: const Icon(Icons.delete_outline), title: const Text('Delete its chapters'), onTap: () => Navigator.pop(c, 'delete')),
        ]),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'open':
        await context.push(novelLocation(n.pluginId, n.path));
        await _load();
      case 'delete':
        await _run('Delete chapters of ${n.name}?', 'Deletes ${_chapters(n.chapters)} (${formatBytes(n.bytes)}), downloaded and saved.',
            'Delete', () async {
          ref.read(servicesProvider).downloads.cancel(n.novelId);
          return 'Deleted ${_chapters(await ref.read(servicesProvider).novels.deleteDownloads(n.novelId))}';
        });
    }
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
