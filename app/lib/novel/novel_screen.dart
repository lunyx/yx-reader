import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:plugin_host/plugin_host.dart' show tidyInline;
import 'package:storage/storage.dart';

import '../core/app_log.dart';
import '../core/services.dart';
import '../core/widgets.dart';
import '../library/library_updater.dart';
import '../settings/app_settings.dart';
import '../router.dart';
import '../sources/uninstall_flow.dart';
import 'novel_categories_line.dart';
import 'download_queue.dart';
import '../core/login.dart';
import 'novel_service.dart' show isLockedChapter;
import '../book_folders/book_folder_source.dart' show BookFolderUnavailable, BookFolderSource, isBookFolder;
import 'sections.dart';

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

  /// Why a book folder novel's folder can't be read now ("NAS can't be
  /// reached"): a quiet line instead of an error; the stored list shows.
  String? _folderNote;
  var _descending = false;
  final _scroll = ScrollController();
  final _listKey = GlobalKey(debugLabel: 'chapter-list');
  String? _highlight;

  /// The section picked in the selector (kept for this visit), else the one holding the continue chapter.
  String? _sectionKey;
  String? _startKey;

  static const _rowExtent = 60.0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Finds a chapter by number ("1234") or title text and scrolls to it. With
  /// sections, the search stays in the shown one (numbers repeat in every
  /// volume); if nothing matches there it offers the other sections too.
  Future<void> _jumpTo(List<ChapterWithState> shown, List<ChapterWithState> all, ChapterSection? current) async {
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
    if (q.isEmpty || !mounted) return;
    var list = shown;
    var index = findChapter(list, q);
    if (index < 0 && current != null) {
      final everywhere = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text('No chapter matches "$q" in ${current.name}. Search the other sections too?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Search all')),
          ],
        ),
      );
      if (everywhere != true || !mounted) return;
      final hit = findChapter(all, q);
      if (hit >= 0) {
        final key = all[hit].chapter.section;
        setState(() => _sectionKey = key);
        final inSection = sectionsOf(all).firstWhere((x) => x.key == key).chapters;
        list = _descending ? inSection.reversed.toList() : inSection;
        index = list.indexWhere((c) => c.chapter.path == all[hit].chapter.path);
        await WidgetsBinding.instance.endOfFrame; // the list for the new section is built
      }
    }
    if (index < 0) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No chapter matches "$q"')));
      return;
    }
    if (!mounted) return;
    final sliver = _listKey.currentContext?.findRenderObject() as RenderSliver?;
    if (sliver == null || !_scroll.hasClients) return;
    // The pinned title bar covers the top of the list: place the chapter just
    // below it, with one row of context above.
    final pinnedBar = MediaQuery.paddingOf(context).top + kToolbarHeight;
    final target = sliver.constraints.precedingScrollExtent + index * _rowExtent - pinnedBar - _rowExtent;
    _scroll.jumpTo(target.clamp(0.0, _scroll.position.maxScrollExtent));
    setState(() => _highlight = list[index].chapter.path);
    Future<void>.delayed(const Duration(seconds: 2), () => mounted ? setState(() => _highlight = null) : null);
  }

  Future<void> _pickSection(List<ChapterSection> sections, ChapterSection current) async {
    final key = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.7),
          child: ListView(shrinkWrap: true, children: [
            for (final s in sections)
              ListTile(
                selected: s.key == current.key,
                title: Text(s.name, maxLines: 3, overflow: TextOverflow.ellipsis),
                subtitle: Text('${s.chapters.length} chapters${s.chapters.every((c) => c.read) ? ' · read' : ''}'),
                onTap: () => Navigator.pop(c, s.key),
              ),
          ]),
        ),
      ),
    );
    if (key != null && mounted) {
      setState(() => _sectionKey = key);
      if (_scroll.hasClients) _scroll.jumpTo(0);
    }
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
      final services = ref.read(servicesProvider);
      final start = await services.db.libraryDao.continueChapter(id);
      final startKey = start == null ? null : (await services.db.libraryDao.chapterOf(id, start))?.section;
      if (mounted) {
        setState(() {
          _novelId = id;
          _startKey = startKey;
        });
      }
      unawaited(_refreshIfDue(id));
    } catch (e, st) {
      ref.read(servicesProvider).log.error(LogSource.plugin, '${widget.pluginId}: opening ${widget.path} failed', error: e, stack: st);
      if (mounted) setState(() => _error = e);
    }
  }

  /// Refreshes a stored library novel's chapter list in the background when
  /// the automatic-update rules say it's due: automatic checks on, the skip
  /// rules allow it, and the list is older than the interval. The stored list
  /// shows meanwhile, errors only go to the log, and new chapters count for
  /// the Updates tab and automatic download like in any refresh. A manual
  /// refresh never asks: it always fetches.
  Future<void> _refreshIfDue(String id) async {
    final services = ref.read(servicesProvider);
    final lib = services.db.libraryDao;
    try {
      final novel = await lib.novelById(id);
      if (novel == null || !mounted) return;
      if (isBookFolder(novel.pluginId)) {
        // The folder is checked on every open: reading it needs no network, and
        // an unchanged file is only compared by size and time.
        if (await services.db.sourcesDao.installedPluginById(novel.pluginId) == null) return;
        // A server folder away from home: say so quietly and show the stored list.
        final note = await services.bookFolders.serverUnavailable(novel.pluginId, online: services.network.online);
        if (!mounted) return;
        if (note != null) {
          setState(() => _folderNote = note);
          return;
        }
        setState(() => _refreshing = true);
        await services.novels.refreshNovel(novel.pluginId, novel.path);
        if (mounted && _folderNote != null) setState(() => _folderNote = null);
        return;
      }
      final settings = UpdateSettings.fromJson(await services.db.settingsDao.getSetting(updateSettingsKey));
      final due = LibraryUpdater.dueOnOpen(
        novel: novel,
        started: await lib.continueChapter(id) != null,
        excluded: await services.db.categoriesDao.isNovelExcluded(id),
        fetchedAt: await lib.chapterListFetchedAt(id),
        now: DateTime.now(),
        settings: settings,
      );
      if (!due || !mounted) return;
      if (!services.network.online) return; // offline: the stored list shows
      if (await services.db.sourcesDao.installedPluginById(novel.pluginId) == null) return; // nothing to ask
      setState(() => _refreshing = true);
      await services.novels.refreshNovel(novel.pluginId, novel.path);
    } on BookFolderUnavailable catch (e) {
      services.log.info(LogSource.app, '${widget.pluginId}: ${e.reason}');
      if (mounted) setState(() => _folderNote = e.reason);
    } catch (e, st) {
      services.log.warn(LogSource.plugin, '${widget.pluginId}: refreshing ${widget.path} on open failed', details: '$e\n$st');
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    try {
      await ref.read(servicesProvider).novels.refreshNovel(widget.pluginId, widget.path);
      if (mounted && _folderNote != null) setState(() => _folderNote = null);
    } on BookFolderUnavailable catch (e) {
      // A book folder that can't be read now: the quiet line, and the reason once.
      if (mounted) {
        setState(() => _folderNote = e.reason);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.reason)));
      }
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
                hint: ref.read(servicesProvider).blockedNotes.hintFor(widget.pluginId),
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
    final sections = sectionsOf(chapters);
    final grouped = isGrouped(
      sectionCount: sections.length,
      bookFolder: isBookFolder(novel.pluginId),
      mode: ref.watch(groupModeProvider(id)).value ?? GroupMode.followDefault,
      defaultOn: ref.watch(chapterListSettingsProvider).value?.groupOnlineBySection ?? false,
    );
    final current = grouped
        ? (sections.where((s) => s.key == _sectionKey).firstOrNull ?? sections.where((s) => s.key == _startKey).firstOrNull ?? sections.first)
        : null;
    final shown = current?.chapters ?? chapters;
    final ordered = _descending ? shown.reversed.toList() : shown;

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
            title: _CopyOnLongPress(
              text: tidyInline(novel.customName ?? novel.name) ?? novel.name,
              child: Text(novel.customName ?? novel.name, overflow: TextOverflow.ellipsis),
            ),
            actions: [
              IconButton(icon: const Icon(Icons.manage_search), tooltip: 'Jump to chapter', onPressed: () => _jumpTo(ordered, chapters, current)),
              PopupMenuButton<_Download>(
                icon: const Icon(Icons.download_outlined),
                tooltip: 'Download',
                onSelected: (choice) => _download(novel, chapters, choice),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: _Download.next1, child: Text('Next chapter')),
                  PopupMenuItem(value: _Download.next5, child: Text('Next 5 chapters')),
                  PopupMenuItem(value: _Download.next10, child: Text('Next 10 chapters')),
                  PopupMenuItem(value: _Download.custom, child: Text('Custom…')),
                  PopupMenuItem(value: _Download.unread, child: Text('Unread')),
                  PopupMenuItem(value: _Download.all, child: Text('All')),
                  PopupMenuDivider(),
                  PopupMenuItem(value: _Download.delete, child: Text('Delete downloads')),
                ],
              ),
              // Progress shows in the bar while a refresh runs; the actions live in the menu.
              if (_refreshing)
                const Padding(padding: EdgeInsets.all(14), child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))),
              PopupMenuButton<_More>(
                tooltip: 'More',
                onSelected: (choice) async {
                  switch (choice) {
                    case _More.refresh:
                      _refresh();
                    case _More.edit:
                      context.push(editNovelLocation(id));
                    case _More.original:
                      // The volume of the selected section (or the first), from the start of the book.
                      final path = (current?.chapters ?? chapters).firstOrNull?.chapter.path;
                      final parts = path == null ? null : BookFolderSource.parseChapterPath(path);
                      if (parts != null && context.mounted) context.push(viewOriginalLocation(novel.pluginId, parts.novel, parts.file));
                    case _More.browser:
                      final url = await services.sources.resolveUrl(novel.pluginId, novel.path, isNovel: true);
                      if (context.mounted) context.push(webViewLocation(url, pluginId: novel.pluginId));
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: _More.refresh,
                    enabled: !_refreshing,
                    child: const _MenuRow(Icons.refresh, 'Refresh'),
                  ),
                  const PopupMenuItem(
                    value: _More.edit,
                    child: _MenuRow(Icons.edit_outlined, 'Edit'),
                  ),
                  // A book folder novel has no web page: it shows the original EPUB instead.
                  if (isBookFolder(novel.pluginId))
                    const PopupMenuItem(
                      value: _More.original,
                      child: _MenuRow(Icons.menu_book_outlined, 'View original'),
                    )
                  else
                    const PopupMenuItem(
                      value: _More.browser,
                      child: _MenuRow(Icons.public, 'Open in browser'),
                    ),
                ],
              ),
            ],
          ),
          SliverToBoxAdapter(child: _Header(novel: novel)),
          if (_folderNote != null)
            SliverToBoxAdapter(
              child: Padding(
                key: const ValueKey('folder-note'),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Row(children: [
                  Icon(Icons.cloud_off_outlined, size: 16, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(_folderNote!, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ),
                ]),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    icon: Icon(novel.inLibrary ? Icons.favorite : Icons.favorite_border),
                    label: Text(novel.inLibrary ? 'In library' : 'Add to library'),
                    onPressed: () async {
                      final removing = novel.inLibrary;
                      await lib.setInLibrary(id, !removing);
                      if (removing && context.mounted) await offerUninstallIfUnused(context, services, novel.pluginId);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ContinueButton(
                    novelId: id,
                    chapters: chapters,
                    onOpen: (c) => setState(() => _sectionKey = c.chapter.section),
                  ),
                ),
              ]),
            ),
          ),
          if (current != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: OutlinedButton(
                  key: const ValueKey('section-selector'),
                  onPressed: () => _pickSection(sections, current),
                  child: Row(children: [
                    Expanded(
                      // Long volume names wrap rather than being cut off.
                      child: Text('${current.name} · ${sections.indexOf(current) + 1} of ${sections.length}', maxLines: 3, overflow: TextOverflow.ellipsis),
                    ),
                    const Icon(Icons.arrow_drop_down),
                  ]),
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: ExpiredLoginBanner(pluginId: novel.pluginId, hasLockedChapters: chapters.any((c) => isLockedChapter(c.chapter.name))),
          ),
          SliverToBoxAdapter(
            child: ListTile(
              title: Text('${shown.length} chapters'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                // Only shows whether the list is grouped; it is changed when editing the novel.
                if (sections.length >= 2)
                  Tooltip(
                    message: grouped ? 'Grouped by section' : 'Not grouped by section',
                    child: Icon(grouped ? Icons.layers : Icons.layers_outlined, key: const ValueKey('grouping-indicator')),
                  ),
                IconButton(
                  icon: Icon(_descending ? Icons.arrow_upward : Icons.arrow_downward),
                  tooltip: _descending ? 'Oldest first' : 'Newest first',
                  onPressed: () => setState(() => _descending = !_descending),
                ),
              ]),
            ),
          ),
          SliverToBoxAdapter(child: _DownloadProgress(novelId: id)),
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
                  if (c.downloaded)
                    const Icon(Icons.download_done, size: 18)
                  else
                    _ChapterDownloadIcon(novelId: id, chapterPath: c.chapter.path),
                  if (c.read) const Icon(Icons.check_circle_outline, size: 18),
                ]),
                onTap: () => context.push(readerLocation(id, c.chapter.path)),
                onLongPress: () => _chapterMenu(context, id, novel.pluginId, c, bookFolder: isBookFolder(novel.pluginId)),
              );
            },
          ),
          const SliverBottomInset(),
        ]),
        ),
      ),
    );
  }

  Future<void> _chapterMenu(BuildContext context, String novelId, String pluginId, ChapterWithState c, {bool bookFolder = false}) async {
    final lib = ref.read(servicesProvider).db.libraryDao;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (c2) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.check), title: Text(c.read ? 'Mark unread' : 'Mark read'), onTap: () => Navigator.pop(c2, 'read')),
          ListTile(leading: const Icon(Icons.done_all), title: const Text('Mark previous as read'), onTap: () => Navigator.pop(c2, 'previous')),
          ListTile(leading: const Icon(Icons.bookmark_outline), title: Text(c.bookmarked ? 'Remove bookmark' : 'Bookmark'), onTap: () => Navigator.pop(c2, 'bookmark')),
          if (isLockedChapter(c.chapter.name))
            ListTile(
              enabled: false,
              leading: const Icon(Icons.lock_outline),
              title: const Text('Locked'),
              subtitle: Text(ref.read(loginStatusProvider(pluginId)).value?.expired ?? false
                  ? 'Your login has expired: log in again to unlock it'
                  : 'Unlock it on the site, then refresh the chapter list'),
            )
          else if (!c.downloaded)
            ListTile(leading: const Icon(Icons.download_outlined), title: const Text('Download'), onTap: () => Navigator.pop(c2, 'download'))
          else
            ListTile(leading: const Icon(Icons.refresh), title: const Text('Download again'), onTap: () => Navigator.pop(c2, 'again')),
          if (c.downloaded)
            ListTile(leading: const Icon(Icons.delete_outline), title: const Text('Delete download'), onTap: () => Navigator.pop(c2, 'delete')),
          if (bookFolder)
            ListTile(leading: const Icon(Icons.menu_book_outlined), title: const Text('View original'), onTap: () => Navigator.pop(c2, 'original')),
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
      case 'download':
        final novel = await lib.novelById(novelId);
        if (novel != null) ref.read(servicesProvider).downloads.enqueue(novel, [c.chapter.path], manual: true);
      case 'delete':
        await ref.read(servicesProvider).novels.deleteDownloads(novelId, [c.chapter.path]);
      case 'original':
        final parts = BookFolderSource.parseChapterPath(c.chapter.path);
        if (parts != null && context.mounted) context.push(viewOriginalLocation(pluginId, parts.novel, parts.file, key: parts.key));
      case 'again':
        if (!context.mounted) return;
        final services = ref.read(servicesProvider);
        final messenger = ScaffoldMessenger.of(context);
        final novel = await lib.novelById(novelId);
        if (novel == null) return;
        try {
          await services.novels.downloadAgain(novel, c.chapter.path);
          messenger.showSnackBar(SnackBar(content: Text('Downloaded ${c.chapter.name} again')));
        } catch (e, st) {
          services.log.error(LogSource.plugin, 'Downloading ${c.chapter.path} again failed', error: e, stack: st);
          messenger.showSnackBar(SnackBar(content: Text(describeError(e))));
        }
    }
  }

  Future<void> _download(NovelRow novel, List<ChapterWithState> chapters, _Download choice) async {
    final services = ref.read(servicesProvider);
    final messenger = ScaffoldMessenger.of(context);
    void say(String m) => messenger.showSnackBar(SnackBar(content: Text(m)));
    if (choice == _Download.delete) {
      final count = chapters.where((c) => c.downloaded).length;
      final queued = services.downloads.progressOf(novel.id)?.remaining ?? 0;
      if (count == 0 && queued == 0) return say('No downloaded chapters');
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Delete downloads?'),
          content: Text('Deletes $count downloaded chapter${count == 1 ? '' : 's'} of this novel'
              '${queued > 0 ? ' and cancels $queued queued' : ''}.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
          ],
        ),
      );
      if (ok != true) return;
      services.downloads.cancel(novel.id);
      final deleted = await services.novels.deleteDownloads(novel.id);
      return say('Deleted $deleted chapter${deleted == 1 ? '' : 's'}');
    }
    int? count = switch (choice) { _Download.next1 => 1, _Download.next5 => 5, _Download.next10 => 10, _ => null };
    if (choice == _Download.custom) {
      count = await _askCount();
      if (count == null) return;
    }
    final from = await services.db.libraryDao.continueChapter(novel.id);
    final (:paths, :locked) = downloadSelection(chapters, all: choice == _Download.all, count: count, fromPath: from);
    final skipped = locked == 0 ? '' : ' · $locked locked skipped';
    if (paths.isEmpty) return say(locked == 0 ? 'Nothing to download' : 'Nothing to download$skipped');
    final added = services.downloads.enqueue(novel, paths, manual: true);
    say(added == 0 ? 'Already queued$skipped' : 'Downloading $added chapter${added == 1 ? '' : 's'}$skipped');
  }

  Future<int?> _askCount() async {
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Download next chapters'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: 'Number of chapters'),
          onSubmitted: (v) => Navigator.pop(c, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, controller.text), child: const Text('Download')),
        ],
      ),
    );
    final n = int.tryParse(text?.trim() ?? '');
    return n == null || n <= 0 ? null : n;
  }
}

final _pluginNameProvider = FutureProvider.family<String?, String>(
    (ref, id) async => (await ref.watch(servicesProvider).db.sourcesDao.installedPluginById(id))?.name);

/// The names of a novel's categories, in category order.
final _categoryNamesProvider = StreamProvider.family<List<String>, String>(
    (ref, novelId) => ref.watch(servicesProvider).db.categoriesDao.watchCategoryNamesOf(novelId));

class _Header extends ConsumerStatefulWidget {
  const _Header({required this.novel});
  final NovelRow novel;
  @override
  ConsumerState<_Header> createState() => _HeaderState();
}

class _HeaderState extends ConsumerState<_Header> {
  var _expanded = false;
  @override
  Widget build(BuildContext context) {
    final n = widget.novel;
    final text = Theme.of(context).textTheme;
    final categories = ref.watch(_categoryNamesProvider(n.id)).value ?? const <String>[];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 100,
            height: 150,
            child: ClipRRect(borderRadius: BorderRadius.circular(8), child: Cover(url: n.customCover ?? n.cover, pluginId: n.customCover == null ? n.pluginId : null)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _CopyOnLongPress(
                text: tidyInline(n.customName ?? n.name) ?? n.name,
                child: Text(tidyInline(n.customName ?? n.name) ?? n.name, style: text.titleLarge),
              ),
              // Tidied here too: novels stored before plugin output was cleaned up.
              if (n.author != null) Text(tidyInline(n.author!) ?? '', style: text.bodyMedium),
              if (n.artist != null && n.artist != n.author) Text(tidyInline(n.artist!) ?? '', style: text.bodySmall),
              const SizedBox(height: 4),
              Text('${n.status} · ${ref.watch(_pluginNameProvider(n.pluginId)).value ?? n.pluginId}', style: text.bodySmall),
              // Your categories (not the source's genres, which are chips below); edited on the Edit screen.
              if (n.inLibrary && categories.isNotEmpty) ...[
                const SizedBox(height: 4),
                NovelCategoriesLine(names: categories),
              ],
            ]),
          ),
        ]),
        if (n.summary != null) ...[
          const SizedBox(height: 12),
          _Summary(text: n.summary!, expanded: _expanded, onToggle: () => setState(() => _expanded = !_expanded)),
        ],
        if (n.genres.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final g in n.genres) Chip(label: Text(g), visualDensity: VisualDensity.compact)]),
        ],
      ]),
    );
  }
}

/// The novel's description: three lines, and when it's longer, a fade over
/// the last line and an arrow to show it all (tapping the text works too).
class _Summary extends StatelessWidget {
  const _Summary({required this.text, required this.expanded, required this.onToggle});
  final String text;
  final bool expanded;
  final VoidCallback onToggle;

  static const _lines = 3;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(Theme.of(context).textTheme.bodyMedium);
    return LayoutBuilder(builder: (context, c) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        maxLines: _lines,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: c.maxWidth);
      final long = painter.didExceedMaxLines;
      painter.dispose();
      if (!long) return Text(text, style: style);

      final collapsedText = Text(text, style: style, maxLines: _lines, overflow: TextOverflow.clip);
      final background = Theme.of(context).scaffoldBackgroundColor;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          onTap: onToggle,
          child: expanded
              ? Text(text, style: style)
              : Stack(children: [
                  collapsedText,
                  // Fade the last line into the background.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: (style.fontSize ?? 14) * (style.height ?? 1.4) * 1.2,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [background.withValues(alpha: 0), background],
                          ),
                        ),
                      ),
                    ),
                  ),
                ]),
        ),
        Center(
          child: IconButton(
            icon: Icon(expanded ? Icons.expand_less : Icons.expand_more),
            tooltip: expanded ? 'Show less' : 'Show more',
            visualDensity: VisualDensity.compact,
            onPressed: onToggle,
          ),
        ),
      ]);
    });
  }
}

/// Long press (or right-click) copies [text], e.g. the novel's name.
class _CopyOnLongPress extends StatelessWidget {
  const _CopyOnLongPress({required this.text, required this.child});
  final String text;
  final Widget child;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Name copied'), duration: Duration(seconds: 2)));
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPress: () => _copy(context),
        onSecondaryTap: () => _copy(context),
        child: child,
      );
}

class _ContinueButton extends ConsumerWidget {
  const _ContinueButton({required this.novelId, required this.chapters, required this.onOpen});
  final String novelId;
  final List<ChapterWithState> chapters;

  /// Called with the chapter being opened, so the list can show its section.
  final void Function(ChapterWithState chapter) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Rebuilt when the chapter list or read marks change, so this follows them.
    return FutureBuilder<String?>(
      future: ref.read(servicesProvider).db.libraryDao.continueChapter(novelId),
      builder: (context, snap) {
        final path = snap.data;
        ChapterWithState? target;
        if (path != null) {
          target = chapters.where((c) => c.chapter.path == path).firstOrNull;
        }
        target ??= chapters.where((c) => !c.read).firstOrNull ?? chapters.firstOrNull;
        return FilledButton.icon(
          icon: const Icon(Icons.play_arrow),
          label: Text(path == null ? 'Start reading' : 'Continue', overflow: TextOverflow.ellipsis),
          onPressed: target == null
              ? null
              : () {
                  onOpen(target!);
                  context.push(readerLocation(novelId, target.chapter.path, atTts: true));
                },
        );
      },
    );
  }
}

/// Index of the chapter matching [query]. For a number: a title like
/// "Chapter 4439: Dao Bone" (or "Ch. 4439", "Episode 4439") first, then the
/// plugin's number field (some sources use it for the list position, e.g.
/// Wuxia World, where side stories shift it), then the number anywhere in a
/// title ("Side Story 2"). Otherwise the first title containing the text.
/// -1 if none.
int findChapter(List<ChapterWithState> chapters, String query) {
  final q = query.trim().toLowerCase();
  final n = num.tryParse(q);
  if (n != null) {
    final number = RegExp.escape(q);
    final labelled = RegExp('(^|[^a-z])(chapter|chap\\.?|ch\\.?|episode|ep\\.?)\\s*$number(\$|[^0-9])');
    final byLabel = chapters.indexWhere((c) => labelled.hasMatch(c.chapter.name.toLowerCase()));
    if (byLabel >= 0) return byLabel;
    final byNumber = chapters.indexWhere((c) => c.chapter.number == n);
    if (byNumber >= 0) return byNumber;
    final word = RegExp('(^|[^0-9.])$number(\$|[^0-9])');
    final byTitle = chapters.indexWhere((c) => word.hasMatch(c.chapter.name.toLowerCase()));
    if (byTitle >= 0) return byTitle;
  }
  return chapters.indexWhere((c) => c.chapter.name.toLowerCase().contains(q));
}

enum _More { refresh, edit, browser, original }

/// An icon and a label for a menu item.
class _MenuRow extends StatelessWidget {
  const _MenuRow(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(children: [Icon(icon, size: 20), const SizedBox(width: 12), Flexible(child: Text(label))]);
}

enum _Download { next1, next5, next10, custom, unread, all, delete }

/// Chapters to download, in source order, skipping downloaded ones.
/// [all]: every chapter. Otherwise unread chapters only; with [count], the
/// next [count] starting at [fromPath] (the furthest chapter reached), or at
/// the start if the novel hasn't been read.
({List<String> paths, int locked}) downloadSelection(List<ChapterWithState> chapters,
    {bool all = false, int? count, String? fromPath}) {
  var start = fromPath == null ? 0 : chapters.indexWhere((c) => c.chapter.path == fromPath);
  if (start < 0 || all || count == null) start = 0;
  final picked = <String>[];
  var locked = 0;
  for (final c in chapters.skip(start)) {
    if (c.downloaded || (!all && c.read)) continue;
    // Locked chapters count toward "next N" but can't be downloaded (only a preview).
    if (isLockedChapter(c.chapter.name)) {
      locked++;
    } else {
      picked.add(c.chapter.path);
    }
    if (count != null && picked.length + locked >= count) break;
  }
  return (paths: picked, locked: locked);
}

class _DownloadProgress extends ConsumerWidget {
  const _DownloadProgress({required this.novelId});
  final String novelId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue = ref.watch(servicesProvider).downloads;
    return ListenableBuilder(
      listenable: queue,
      builder: (context, _) {
        final p = queue.progressOf(novelId);
        if (p == null) return const SizedBox.shrink();
        final finished = p.done + p.failed;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 4, 4),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Downloading ${finished + 1} of ${p.total}${p.failed > 0 ? ' · ${p.failed} failed' : ''}',
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 4),
                LinearProgressIndicator(value: p.total == 0 ? null : finished / p.total),
              ]),
            ),
            IconButton(icon: const Icon(Icons.close), tooltip: 'Cancel downloads', onPressed: () => queue.cancel(novelId)),
          ]),
        );
      },
    );
  }
}

class _ChapterDownloadIcon extends ConsumerWidget {
  const _ChapterDownloadIcon({required this.novelId, required this.chapterPath});
  final String novelId;
  final String chapterPath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue = ref.watch(servicesProvider).downloads;
    return ListenableBuilder(
      listenable: queue,
      builder: (context, _) => switch (queue.statusOf(novelId, chapterPath)) {
        ChapterDownloadStatus.none => const SizedBox.shrink(),
        ChapterDownloadStatus.queued => Icon(Icons.schedule, size: 18, color: Theme.of(context).disabledColor),
        ChapterDownloadStatus.downloading => const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)),
      },
    );
  }
}
