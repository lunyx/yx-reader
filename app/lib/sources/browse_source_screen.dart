import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:plugin_host/plugin_host.dart';

import '../core/app_log.dart';
import '../core/services.dart';
import '../core/widgets.dart';
import '../book_folders/book_folder_source.dart' show isBookFolder;
import '../router.dart';

/// A source's popular / latest list or search results, with endless scrolling.
class BrowseSourceScreen extends ConsumerStatefulWidget {
  const BrowseSourceScreen({super.key, required this.pluginId});
  final String pluginId;

  @override
  ConsumerState<BrowseSourceScreen> createState() => _BrowseSourceScreenState();
}

class _BrowseSourceScreenState extends ConsumerState<BrowseSourceScreen> {
  final _novels = <NovelItem>[];
  final _seen = <String>{};
  PluginMetadata? _meta;
  var _page = 0;
  var _loading = false;
  var _end = false;
  var _latest = false;
  String? _search;
  Object? _error;
  var _generation = 0;

  /// A server book folder that can't be reached: the novels it was last seen
  /// with show, under this quiet line.
  String? _folderNote;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    _generation++;
    _novels.clear();
    _seen.clear();
    _page = 0;
    _end = false;
    _error = null;
    _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || _end) return;
    final generation = _generation;
    setState(() => _loading = true);
    final services = ref.read(servicesProvider);
    try {
      _meta ??= await services.plugins.ensureLoaded(widget.pluginId);
      final page = _page + 1;
      final note = page == 1 && isBookFolder(widget.pluginId)
          ? services.bookFolders.serverUnavailable(widget.pluginId, online: services.network.online)
          : Future<String?>.value(_folderNote);
      final items = _search != null
          ? await services.sources.searchNovels(widget.pluginId, _search!, page)
          : await services.sources.popularNovels(widget.pluginId, page, showLatest: _latest);
      final folderNote = await note;
      if (generation != _generation || !mounted) return;
      _folderNote = folderNote;
      final fresh = items.where((n) => _seen.add(n.path)).toList();
      setState(() {
        _page = page;
        _novels.addAll(fresh);
        _end = fresh.isEmpty;
      });
    } catch (e, st) {
      services.log.error(LogSource.plugin, '${widget.pluginId}: ${_search != null ? 'search "$_search"' : (_latest ? 'latest' : 'popular')} page ${_page + 1} failed', error: e, stack: st);
      if (generation == _generation && mounted) setState(() => _error = e);
    } finally {
      if (generation == _generation && mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final headers = _meta?.imageRequestInit.headers ?? const <String, String>{};
    return Scaffold(
      appBar: AppBar(
        title: _SearchTitle(
          title: _meta?.name ?? widget.pluginId,
          onSearch: (q) {
            _search = q.isEmpty ? null : q;
            _reset();
          },
        ),
        actions: [
          if (_meta != null)
            IconButton(
              icon: const Icon(Icons.public),
              // Local has no site: its web view is the file navigator.
              tooltip: isBookFolder(widget.pluginId) ? 'Files' : 'Open in browser',
              onPressed: () => context.push(isBookFolder(widget.pluginId) ? bookFolderFilesLocation(widget.pluginId) : webViewLocation(_meta!.site, pluginId: widget.pluginId)),
            ),
        ],
      ),
      body: Column(children: [
        if (_search == null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: SegmentedButton<bool>(
              segments: const [ButtonSegment(value: false, label: Text('Popular')), ButtonSegment(value: true, label: Text('Latest'))],
              selected: {_latest},
              onSelectionChanged: (s) {
                _latest = s.first;
                _reset();
              },
            ),
          ),
        Expanded(
          child: _novels.isEmpty && _error != null
              ? ErrorRetry(
                  error: _error!,
                  hint: ref.read(servicesProvider).blockedNotes.hintFor(widget.pluginId),
                  onRetry: _reset,
                  extra: _meta == null
                      ? null
                      : OutlinedButton(
                          onPressed: () => context.push(isBookFolder(widget.pluginId) ? bookFolderFilesLocation(widget.pluginId) : webViewLocation(_meta!.site, pluginId: widget.pluginId)),
                          child: Text(isBookFolder(widget.pluginId) ? 'Files' : 'Open in browser'),
                        ),
                )
              : LayoutBuilder(builder: (context, c) {
                  return NotificationListener<ScrollNotification>(
                    onNotification: (n) {
                      if (n.metrics.extentAfter < 600) _loadMore();
                      return false;
                    },
                    child: CustomScrollView(slivers: [
                      if (_folderNote != null)
                        SliverToBoxAdapter(
                          child: Padding(
                            key: const ValueKey('folder-note'),
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                            child: Row(children: [
                              Icon(Icons.cloud_off_outlined, size: 16, color: Theme.of(context).colorScheme.onSurfaceVariant),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text('$_folderNote Showing the novels it had last time.',
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                              ),
                            ]),
                          ),
                        ),
                      SliverPadding(
                        padding: const EdgeInsets.all(8),
                        sliver: SliverNovelGrid(
                          columns: gridColumns(c.maxWidth),
                          itemCount: _novels.length,
                          itemBuilder: (_, i) {
                            final n = _novels[i];
                            return _NovelTile(
                              title: n.name,
                              cover: Cover(url: n.cover, headers: headers, pluginId: widget.pluginId),
                              onTap: () => context.push(novelLocation(widget.pluginId, n.path)),
                            );
                          },
                        ),
                      ),
                      if (_loading)
                        const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))),
                      const SliverBottomInset(),
                    ]),
                  );
                }),
        ),
      ]),
    );
  }
}

class _SearchTitle extends StatefulWidget {
  const _SearchTitle({required this.title, required this.onSearch});
  final String title;
  final ValueChanged<String> onSearch;
  @override
  State<_SearchTitle> createState() => _SearchTitleState();
}

class _SearchTitleState extends State<_SearchTitle> {
  var _searching = false;
  @override
  Widget build(BuildContext context) => _searching
      ? TextField(
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'Search ${widget.title}',
            border: InputBorder.none,
            suffixIcon: IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                setState(() => _searching = false);
                widget.onSearch('');
              },
            ),
          ),
          textInputAction: TextInputAction.search,
          onSubmitted: widget.onSearch,
        )
      : Row(children: [
          Expanded(child: Text(widget.title, overflow: TextOverflow.ellipsis)),
          IconButton(icon: const Icon(Icons.search), onPressed: () => setState(() => _searching = true)),
        ]);
}

/// Cover shape shared by every tile: all covers in a row are the same size,
/// and the title below takes whatever height it needs.
const coverAspectRatio = 2 / 3;

class _NovelTile extends StatelessWidget {
  const _NovelTile({super.key, required this.title, required this.cover, required this.onTap, this.badge, this.sourceMissing = false});
  final String title;
  final Widget cover;
  final VoidCallback onTap;
  final String? badge;

  /// The novel's source isn't installed: marked on the cover.
  final bool sourceMissing;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AspectRatio(
            aspectRatio: coverAspectRatio,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Stack(fit: StackFit.expand, children: [
                cover,
                if (sourceMissing)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: Tooltip(
                      message: "Source not installed",
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(color: Theme.of(context).colorScheme.errorContainer, shape: BoxShape.circle),
                        child: Icon(Icons.link_off, size: 14, color: Theme.of(context).colorScheme.onErrorContainer),
                      ),
                    ),
                  ),
                if (badge != null)
                  Positioned(
                    top: 4,
                    left: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, borderRadius: BorderRadius.circular(6)),
                      child: Text(badge!, style: TextStyle(color: Theme.of(context).colorScheme.onPrimary, fontSize: 12)),
                    ),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 4),
          Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
        ]),
      );
}

/// Shared with the library grid.
class NovelTile extends _NovelTile {
  const NovelTile({super.key, required super.title, required super.cover, required super.onTap, super.badge, super.sourceMissing});
}

/// A grid of tiles in rows: covers are all the same size, each row is as tall
/// as its longest title, and rows are built lazily.
class SliverNovelGrid extends StatelessWidget {
  const SliverNovelGrid({super.key, required this.columns, required this.itemCount, required this.itemBuilder, this.spacing = 8});
  final int columns;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final rows = (itemCount / columns).ceil();
    return SliverList.separated(
      itemCount: rows,
      separatorBuilder: (_, _) => SizedBox(height: spacing),
      itemBuilder: (context, row) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var c = 0; c < columns; c++) ...[
          if (c > 0) SizedBox(width: spacing),
          Expanded(child: row * columns + c < itemCount ? itemBuilder(context, row * columns + c) : const SizedBox()),
        ],
      ]),
    );
  }
}
