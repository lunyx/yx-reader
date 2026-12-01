import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:plugin_host/plugin_host.dart';

import '../core/app_log.dart';
import '../core/services.dart';
import '../core/widgets.dart';
import '../router.dart';
import 'plugin_manager.dart';

/// A novel found in a source that isn't installed.
class SourcePreviewArgs {
  const SourcePreviewArgs({required this.plugin, required this.path, this.name, this.cover});
  final AvailablePlugin plugin;
  final String path;
  final String? name;
  final String? cover;
}

/// Chapter count when only the first and last pages of a paged list were read:
/// the pages in between are assumed as full as the first.
int estimateChapterCount({required int firstPage, required int? totalPages, int? lastPage}) {
  if (totalPages == null || totalPages <= 1 || lastPage == null) return firstPage;
  return firstPage * (totalPages - 1) + lastPage;
}

/// Details of a novel from a source that isn't installed, read without
/// installing anything: check the author, description and chapter count, then
/// add it (which installs the source, after asking).
class SourcePreviewScreen extends ConsumerStatefulWidget {
  const SourcePreviewScreen({super.key, required this.args});
  final SourcePreviewArgs args;

  @override
  ConsumerState<SourcePreviewScreen> createState() => _SourcePreviewScreenState();
}

class _SourcePreviewScreenState extends ConsumerState<SourcePreviewScreen> {
  SourceNovel? _novel;
  Object? _error;
  var _count = 0;
  var _estimated = false;
  String? _firstChapter, _lastChapter;
  var _adding = false;
  late final AppServices _services = ref.read(servicesProvider);

  AvailablePlugin get _plugin => widget.args.plugin;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final meta = await _services.plugins.loadWithoutInstalling(_plugin);
      final n = await _services.host.parseNovel(_plugin.id, widget.args.path);
      var first = n.chapters.length;
      var last = n.chapters.isEmpty ? null : n.chapters.last.name;
      final head = n.chapters.isEmpty ? null : n.chapters.first.name;
      int? lastPageCount;
      final pages = n.totalPages ?? 1;
      if (meta.hasParsePage && pages > 1) {
        final page = await _services.host.parsePage(_plugin.id, widget.args.path, '$pages');
        lastPageCount = page.chapters.length;
        if (page.chapters.isNotEmpty) last = page.chapters.last.name;
      }
      if (!mounted) return;
      setState(() {
        _novel = n;
        _count = estimateChapterCount(firstPage: first, totalPages: n.totalPages, lastPage: lastPageCount);
        _estimated = pages > 1 && lastPageCount != null;
        _firstChapter = head;
        _lastChapter = last;
      });
    } catch (e, st) {
      _services.log.error(LogSource.plugin, '${_plugin.id}: preview of ${widget.args.path} failed', error: e, stack: st);
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  void dispose() {
    // Fire and forget: unload the source again unless the user installed it.
    _services.plugins.releaseIfNotInstalled(_plugin.id);
    super.dispose();
  }

  Future<void> _add() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Install ${_plugin.name}?'),
        content: Text('To add this novel, the source "${_plugin.name}" (${_plugin.lang}) will be installed from its repository:\n\n'
            '${repositoryOf(_plugin)}\n\nPlugins run code from their repository.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Install and add')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _adding = true);
    try {
      await _services.plugins.install(_plugin);
      final id = await _services.novels.openNovel(_plugin.id, widget.args.path);
      await _services.db.libraryDao.setInLibrary(id, true);
      _services.log.info(LogSource.plugin, 'Installed ${_plugin.id} from a search and added ${widget.args.path}');
      if (mounted) context.pushReplacement(novelLocation(_plugin.id, widget.args.path));
    } catch (e, st) {
      _services.log.error(LogSource.plugin, 'Installing ${_plugin.id} and adding ${widget.args.path} failed', error: e, stack: st);
      if (mounted) {
        setState(() => _adding = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not add: ${describeError(e)}')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final n = _novel;
    final name = n?.name ?? widget.args.name ?? '';
    final cover = n?.cover ?? widget.args.cover;
    return Scaffold(
      appBar: AppBar(title: Text(name, overflow: TextOverflow.ellipsis)),
      body: _error != null
          ? ErrorRetry(
              error: _error!,
              hint: _services.blockedNotes.hintFor(_plugin.id),
              onRetry: _load,
              extra: OutlinedButton(
                onPressed: () => context.push(webViewLocation('${_plugin.site}${widget.args.path}', pluginId: _plugin.id)),
                child: const Text('Open in browser'),
              ),
            )
          : ListView(padding: const EdgeInsets.all(16), children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(8)),
                child: Text('From ${_plugin.name} (${_plugin.lang}), a source that is not installed. Adding the novel installs it.',
                    style: text.bodySmall),
              ),
              const SizedBox(height: 16),
              if (n == null)
                const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
              else ...[
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: 110, child: AspectRatio(aspectRatio: 2 / 3, child: ClipRRect(borderRadius: BorderRadius.circular(8), child: Cover(url: cover)))),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tidyInline(n.name) ?? n.name, style: text.titleLarge),
                      if (n.author != null) Text(tidyInline(n.author!) ?? '', style: text.bodyMedium),
                      const SizedBox(height: 4),
                      Text('${n.status.label} · ${_estimated ? 'about ' : ''}$_count chapter${_count == 1 ? '' : 's'}', style: text.bodySmall),
                      if (n.genres.isNotEmpty) Text(n.genres.join(', '), style: text.bodySmall),
                    ]),
                  ),
                ]),
                const SizedBox(height: 16),
                if (_firstChapter != null) Text('First chapter: $_firstChapter', style: text.bodySmall),
                if (_lastChapter != null) Text('Latest chapter: $_lastChapter', style: text.bodySmall),
                const SizedBox(height: 16),
                if (n.summary != null) Text(n.summary!, style: text.bodyMedium) else Text('No description.', style: text.bodySmall),
                const SizedBox(height: 24),
                Wrap(spacing: 8, children: [
                  FilledButton.icon(
                    onPressed: _adding ? null : _add,
                    icon: _adding ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.library_add),
                    label: const Text('Add to library'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => context.push(webViewLocation('${_plugin.site}${n.path}', pluginId: _plugin.id)),
                    icon: const Icon(Icons.public),
                    label: const Text('Open in browser'),
                  ),
                ]),
              ],
              const BottomInset(),
            ]),
    );
  }
}

/// Where a source comes from, for the install prompt.
String repositoryOf(AvailablePlugin p) => p.repositoryUrl;
