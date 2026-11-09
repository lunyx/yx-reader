import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:storage/storage.dart';

import '../core/app_log.dart';
import '../core/services.dart';
import '../core/widgets.dart';
import '../router.dart';

final _novelProvider = StreamProvider.family<NovelRow?, String>(
    (ref, id) => ref.watch(servicesProvider).db.libraryDao.watchNovel(id));
final _chaptersProvider = StreamProvider.family<List<ChapterWithState>, String>(
    (ref, id) => ref.watch(servicesProvider).db.libraryDao.watchChapters(id));

/// Novel details and chapter list. Opened from a source by plugin + path; the
/// novel is fetched and stored the first time.
class NovelScreen extends ConsumerStatefulWidget {
  const NovelScreen({super.key, required this.pluginId, required this.path});
  final String pluginId;
  final String path;

  @override
  ConsumerState<NovelScreen> createState() => _NovelScreenState();
}

class _NovelScreenState extends ConsumerState<NovelScreen> {
  String? _novelId;
  Object? _error;
  var _refreshing = false;
  var _descending = false;
  final _scroll = ScrollController();
  final _listKey = GlobalKey(debugLabel: 'chapter-list');
  String? _highlight;

  static const _rowExtent = 60.0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Finds a chapter by number ("1234") or title text and scrolls to it.
  Future<void> _jumpTo(List<ChapterWithState> ordered) async {
    final controller = TextEditingController();
    final query = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Jump to chapter'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Chapter number or title'),
          textInputAction: TextInputAction.go,
          onSubmitted: (v) => Navigator.pop(c, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, controller.text), child: const Text('Go')),
        ],
      ),
    );
    final q = query?.trim() ?? '';
    if (q.isEmpty) return;
    final index = findChapter(ordered, q);
    if (index < 0) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No chapter matches "$q"')));
      return;
    }
    final sliver = _listKey.currentContext?.findRenderObject() as RenderSliver?;
    if (sliver == null || !_scroll.hasClients) return;
    final target = sliver.constraints.precedingScrollExtent + index * _rowExtent - _rowExtent;
    _scroll.jumpTo(target.clamp(0.0, _scroll.position.maxScrollExtent));
    setState(() => _highlight = ordered[index].chapter.path);
    Future<void>.delayed(const Duration(seconds: 2), () => mounted ? setState(() => _highlight = null) : null);
  }

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    setState(() => _error = null);
    try {
      final id = await ref.read(servicesProvider).novels.openNovel(widget.pluginId, widget.path);
      if (mounted) setState(() => _novelId = id);
    } catch (e, st) {
      ref.read(servicesProvider).log.error(LogSource.plugin, '${widget.pluginId}: opening ${widget.path} failed', error: e, stack: st);
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    try {
      await ref.read(servicesProvider).novels.refreshNovel(widget.pluginId, widget.path);
    } catch (e, st) {
      ref.read(servicesProvider).log.error(LogSource.plugin, '${widget.pluginId}: refreshing ${widget.path} failed', error: e, stack: st);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(describeError(e))));
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = _novelId;
    if (id == null) {
      return Scaffold(
        appBar: AppBar(),
        body: _error != null
            ? ErrorRetry(
                error: _error!,
                onRetry: _open,
                extra: OutlinedButton(
                  onPressed: () async {
                    final site = (await ref.read(servicesProvider).plugins.ensureLoaded(widget.pluginId)).site;
                    if (context.mounted) context.push(webViewLocation('$site${widget.path}', pluginId: widget.pluginId));
                  },
                  child: const Text('Open in browser'),
                ),
              )
            : const Center(child: CircularProgressIndicator()),
      );
    }
    final novel = ref.watch(_novelProvider(id)).value;
    final chapters = ref.watch(_chaptersProvider(id)).value ?? const <ChapterWithState>[];
    final services = ref.watch(servicesProvider);
    final lib = services.db.libraryDao;
    if (novel == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final ordered = _descending ? chapters.reversed.toList() : chapters;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: Scrollbar(
          controller: _scroll,
          interactive: true,
          thumbVisibility: chapters.length > 100,
          child: CustomScrollView(controller: _scroll, slivers: [
          SliverAppBar(
            pinned: true,
            title: Text(novel.customName ?? novel.name, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(icon: const Icon(Icons.manage_search), tooltip: 'Jump to chapter', onPressed: () => _jumpTo(ordered)),
              if (_refreshing) const Padding(padding: EdgeInsets.all(16), child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))),
              IconButton(
                icon: const Icon(Icons.public),
                tooltip: 'Open in browser',
                onPressed: () async {
                  final url = await services.host.resolveUrl(novel.pluginId, novel.path, isNovel: true);
                  if (context.mounted) context.push(webViewLocation(url, pluginId: novel.pluginId));
                },
              ),
            ],
          ),
          SliverToBoxAdapter(child: _Header(novel: novel, userAgent: services.userAgent)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    icon: Icon(novel.inLibrary ? Icons.favorite : Icons.favorite_border),
                    label: Text(novel.inLibrary ? 'In library' : 'Add to library'),
                    onPressed: () => lib.setInLibrary(id, !novel.inLibrary),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: _ContinueButton(novelId: id, chapters: chapters)),
              ]),
            ),
          ),
          SliverToBoxAdapter(
            child: ListTile(
              title: Text('${chapters.length} chapters'),
              trailing: IconButton(
                icon: Icon(_descending ? Icons.arrow_upward : Icons.arrow_downward),
                tooltip: _descending ? 'Oldest first' : 'Newest first',
                onPressed: () => setState(() => _descending = !_descending),
              ),
            ),
          ),
          SliverFixedExtentList.builder(
            key: _listKey,
            itemExtent: _rowExtent,
            itemCount: ordered.length,
            itemBuilder: (_, i) {
              final c = ordered[i];
              final muted = c.read ? Theme.of(context).disabledColor : null;
              return ListTile(
                dense: true,
                selected: c.chapter.path == _highlight,
                selectedTileColor: Theme.of(context).colorScheme.secondaryContainer,
                title: Text(c.chapter.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted)),
                subtitle: c.chapter.releaseTime == null
                    ? null
                    : Text(c.chapter.releaseTime!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted)),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (c.bookmarked) const Icon(Icons.bookmark, size: 18),
                  if (c.downloaded) const Icon(Icons.download_done, size: 18),
                  if (c.read) const Icon(Icons.check_circle_outline, size: 18),
                ]),
                onTap: () => context.push(readerLocation(id, c.chapter.path)),
                onLongPress: () => _chapterMenu(context, id, c),
              );
            },
          ),
        ]),
        ),
      ),
    );
  }

  Future<void> _chapterMenu(BuildContext context, String novelId, ChapterWithState c) async {
    final lib = ref.read(servicesProvider).db.libraryDao;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (c2) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.check), title: Text(c.read ? 'Mark unread' : 'Mark read'), onTap: () => Navigator.pop(c2, 'read')),
          ListTile(leading: const Icon(Icons.done_all), title: const Text('Mark previous as read'), onTap: () => Navigator.pop(c2, 'previous')),
          ListTile(leading: const Icon(Icons.bookmark_outline), title: Text(c.bookmarked ? 'Remove bookmark' : 'Bookmark'), onTap: () => Navigator.pop(c2, 'bookmark')),
        ]),
      ),
    );
    switch (action) {
      case 'read':
        await lib.setRead(novelId, [c.chapter.path], read: !c.read);
      case 'previous':
        await lib.markPreviousRead(novelId, c.chapter.path);
      case 'bookmark':
        await lib.setBookmark(novelId, c.chapter.path, bookmarked: !c.bookmarked);
    }
  }
}

class _Header extends StatefulWidget {
  const _Header({required this.novel, required this.userAgent});
  final NovelRow novel;
  final String userAgent;
  @override
  State<_Header> createState() => _HeaderState();
}

class _HeaderState extends State<_Header> {
  var _expanded = false;
  @override
  Widget build(BuildContext context) {
    final n = widget.novel;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 100,
            height: 150,
            child: ClipRRect(borderRadius: BorderRadius.circular(8), child: Cover(url: n.customCover ?? n.cover, userAgent: widget.userAgent)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(n.customName ?? n.name, style: text.titleLarge),
              if (n.author != null) Text(n.author!, style: text.bodyMedium),
              const SizedBox(height: 4),
              Text('${n.status} · ${n.pluginId}', style: text.bodySmall),
            ]),
          ),
        ]),
        if (n.summary != null) ...[
          const SizedBox(height: 12),
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Text(n.summary!, maxLines: _expanded ? null : 3, overflow: _expanded ? null : TextOverflow.ellipsis),
          ),
        ],
        if (n.genres.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final g in n.genres) Chip(label: Text(g), visualDensity: VisualDensity.compact)]),
        ],
      ]),
    );
  }
}

class _ContinueButton extends ConsumerWidget {
  const _ContinueButton({required this.novelId, required this.chapters});
  final String novelId;
  final List<ChapterWithState> chapters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder<ChapterStateRow?>(
      future: ref.read(servicesProvider).db.libraryDao.continueReading(novelId),
      builder: (context, snap) {
        final last = snap.data;
        ChapterWithState? target;
        if (last != null) {
          target = chapters.where((c) => c.chapter.path == last.chapterPath).firstOrNull;
        }
        target ??= chapters.where((c) => !c.read).firstOrNull ?? chapters.firstOrNull;
        return FilledButton.icon(
          icon: const Icon(Icons.play_arrow),
          label: Text(last == null ? 'Start reading' : 'Continue', overflow: TextOverflow.ellipsis),
          onPressed: target == null ? null : () => context.push(readerLocation(novelId, target!.chapter.path)),
        );
      },
    );
  }
}

/// Index of the chapter matching [query]: an exact chapter number (from the
/// plugin or the title, e.g. "Chapter 4439: Dao Bone"), else the first title
/// containing the text. -1 if none.
int findChapter(List<ChapterWithState> chapters, String query) {
  final q = query.trim().toLowerCase();
  final n = num.tryParse(q);
  if (n != null) {
    final byNumber = chapters.indexWhere((c) => c.chapter.number == n);
    if (byNumber >= 0) return byNumber;
    final word = RegExp('(^|[^0-9.])${RegExp.escape(q)}(\$|[^0-9])');
    final byTitle = chapters.indexWhere((c) => word.hasMatch(c.chapter.name.toLowerCase()));
    if (byTitle >= 0) return byTitle;
  }
  return chapters.indexWhere((c) => c.chapter.name.toLowerCase().contains(q));
}
