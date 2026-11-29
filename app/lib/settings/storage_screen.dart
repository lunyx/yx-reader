import 'package:material_ui/material_ui.dart';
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

/// Settings > Storage: what uses space and ways to free it.
class StorageScreen extends ConsumerStatefulWidget {
  const StorageScreen({super.key});

  @override
  ConsumerState<StorageScreen> createState() => _StorageScreenState();
}

class _StorageScreenState extends ConsumerState<StorageScreen> {
  StorageUsage? _usage;
  List<NovelDownloadUsage> _novels = const [];
  Map<String, String> _sources = const {}; // plugin id -> source name
  var _busy = false;
  var _remembered = 0;

  StorageManager get _storage => ref.read(servicesProvider).storage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final usage = await _storage.usage();
    final novels = await ref.read(servicesProvider).db.downloadsDao.usageByNovel();
    final remembered = await ref.read(servicesProvider).bookFolders.rememberedCount();
    final plugins = await ref.read(servicesProvider).db.sourcesDao.watchInstalledPlugins().first;
    if (!mounted) return;
    setState(() {
      _usage = usage;
      _novels = novels;
      _remembered = remembered;
      _sources = {for (final p in plugins) p.pluginId: p.name};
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

  String _novelSummary(NovelDownloadUsage n) => [
        _sources[n.pluginId] ?? n.pluginId,
        if (n.chapters > 0)
          n.manualChapters == n.chapters
              ? '${_chapters(n.chapters)} downloaded'
              : n.manualChapters == 0
                  ? '${_chapters(n.chapters)} auto-saved'
                  : '${n.manualChapters} downloaded, ${n.chapters - n.manualChapters} auto-saved',
        if (n.readChapters > 0) '${n.readChapters} read' else if (n.hasProgress) 'started',
      ].join(' · ');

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
                  subtitle: Text('${_chapters(u.downloadedChapters)} you downloaded · never removed automatically'),
                  trailing: Text(formatBytes(u.downloadedBytes)),
                ),
                ListTile(
                  title: const Text('Auto-saved while reading'),
                  subtitle: Text('${_chapters(u.savedChapters)} kept by "Save chapters as you read"'),
                  trailing: Text(formatBytes(u.savedBytes)),
                ),
                ListTile(
                  title: const Text('Images'),
                  subtitle: const Text('Kept with downloaded and auto-saved chapters; removed with them'),
                  trailing: Text(formatBytes(u.imageBytes)),
                ),
                ListTile(
                  leading: const Icon(Icons.delete_sweep_outlined),
                  title: const Text('Delete auto-saved chapters'),
                  subtitle: const Text('Downloads are kept'),
                  enabled: !_busy && u.savedChapters > 0,
                  onTap: () => _run(
                    'Delete auto-saved chapters?',
                    'Deletes ${_chapters(u.savedChapters)} auto-saved while reading (${formatBytes(u.savedBytes)}). Downloads are kept. They are fetched again when you open them.',
                    'Delete',
                    () async => 'Deleted ${_chapters(await _storage.deleteSavedChapters())}',
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.done_all),
                  title: const Text('Delete read chapters'),
                  subtitle: const Text('Downloaded and auto-saved copies of chapters marked read'),
                  enabled: !_busy && u.downloadedChapters + u.savedChapters > 0,
                  onTap: () => _run(
                    'Delete read chapters?',
                    'Deletes the downloaded and auto-saved copies of every chapter marked read, in all novels.',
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
                  leading: const Icon(Icons.folder_open_outlined),
                  title: const Text('Scanned book folders'),
                  subtitle: Text(_remembered == 0
                      ? 'Nothing remembered. Each EPUB is read in full the next time its novel is opened'
                      : '${_remembered == 1 ? '1 book' : '$_remembered books'} remembered so unchanged ones are not read again. Tap to forget; progress and downloads are kept'),
                  enabled: !_busy && _remembered > 0,
                  onTap: () => _run(
                    'Forget scanned book folders?',
                    'The next time each book folder novel is opened, its EPUBs are hashed and read again, as on the first import. Reading progress, bookmarks and downloads are kept.',
                    'Forget',
                    () async {
                      await ref.read(servicesProvider).bookFolders.forgetScanned();
                      return 'Forgot $_remembered ${_remembered == 1 ? 'book' : 'books'}';
                    },
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.storage_outlined),
                  title: const Text('Library database'),
                  subtitle: const Text('Novels, chapter lists, reading progress and settings'),
                  trailing: Text(formatBytes(u.databaseBytes)),
                ),
                if (_novels.isNotEmpty) ...[
                  const _Section('Novels'),
                  for (final n in _novels)
                    ListTile(
                      title: Text(n.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                      // The source tells apart the same novel from different sites.
                      subtitle: Text(_novelSummary(n)),
                      trailing: n.bytes > 0 ? Text(formatBytes(n.bytes)) : null,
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
          ListTile(
              title: Text(n.name, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(_novelSummary(n))),
          ListTile(leading: const Icon(Icons.menu_book_outlined), title: const Text('Open novel'), onTap: () => Navigator.pop(c, 'open')),
          if (n.chapters > 0)
            ListTile(
                leading: const Icon(Icons.delete_outline), title: const Text('Delete its chapters'), onTap: () => Navigator.pop(c, 'delete')),
          if (n.hasProgress)
            ListTile(
              leading: const Icon(Icons.restart_alt),
              title: const Text('Reset reading progress'),
              subtitle: const Text('Read marks, where you stopped, History'),
              onTap: () => Navigator.pop(c, 'reset'),
            ),
        ]),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'open':
        await context.push(novelLocation(n.pluginId, n.path));
        await _load();
      case 'reset':
        await _run(
            'Reset reading progress for ${n.name}?',
            'Clears read marks, where you stopped in each chapter, and its History entry, as if you never started. '
                'Bookmarks and downloads are kept.',
            'Reset', () async {
          await ref.read(servicesProvider).db.libraryDao.resetProgress(n.novelId);
          return 'Reading progress reset for ${n.name}';
        });
      case 'delete':
        await _run('Delete chapters of ${n.name}?', 'Deletes ${_chapters(n.chapters)} (${formatBytes(n.bytes)}), downloaded and auto-saved.',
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
