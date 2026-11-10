import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:storage/storage.dart';

import '../core/services.dart';
import '../core/widgets.dart';
import '../router.dart';
import '../settings/app_settings.dart';
import '../sources/browse_source_screen.dart';
import '../sources/sources_screen.dart' show installedPluginsProvider;

final libraryProvider =
    StreamProvider<List<LibraryNovel>>((ref) => ref.watch(servicesProvider).db.libraryDao.watchLibrary());

/// Library novels matching [query] in their title (the custom one too),
/// author or artist, ignoring case. An empty query matches everything.
List<LibraryNovel> filterLibrary(List<LibraryNovel> novels, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return novels;
  bool has(String? s) => s != null && s.toLowerCase().contains(q);
  return [
    for (final l in novels)
      if (has(l.novel.name) || has(l.novel.customName) || has(l.novel.author) || has(l.novel.artist)) l,
  ];
}

/// [novels] ordered by [sort]. Novels without a value for the key (never
/// read, no new chapter found yet) go last either way; ties fall back to the title.
List<LibraryNovel> sortLibrary(List<LibraryNovel> novels, LibrarySort sort) {
  String title(LibraryNovel l) => (l.novel.customName ?? l.novel.name).toLowerCase();
  int byTitle(LibraryNovel a, LibraryNovel b) => title(a).compareTo(title(b));
  // Null keys last regardless of direction.
  int nullable<T extends Comparable<Object>>(T? a, T? b) {
    if (a == null && b == null) return 0;
    if (a == null) return 1;
    if (b == null) return -1;
    return sort.ascending ? a.compareTo(b) : b.compareTo(a);
  }

  final list = [...novels];
  int cmp(LibraryNovel a, LibraryNovel b) {
    final c = switch (sort.key) {
      LibrarySortKey.title => sort.ascending ? byTitle(a, b) : byTitle(b, a),
      LibrarySortKey.lastRead => nullable(a.lastReadAt, b.lastReadAt),
      LibrarySortKey.newestChapter => nullable(a.lastFoundAt, b.lastFoundAt),
      LibrarySortKey.unread => nullable(a.unread, b.unread),
      LibrarySortKey.dateAdded => nullable(a.novel.addedAt, b.novel.addedAt),
      LibrarySortKey.chapters => nullable(a.total, b.total),
    };
    return c != 0 ? c : byTitle(a, b);
  }

  list.sort(cmp);
  return list;
}

class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  Future<void> _update(WidgetRef ref) =>
      ref.read(servicesProvider).updater.run(ref.read(updateSettingsProvider).value ?? const UpdateSettings());

  Future<void> _pickSort(BuildContext context, WidgetRef ref) => showModalBottomSheet<void>(
        context: context,
        builder: (_) => Consumer(builder: (context, ref, _) {
          final sort = ref.watch(librarySortProvider).value ?? const LibrarySort();
          return SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final k in LibrarySortKey.values)
                ListTile(
                  title: Text(k.label),
                  selected: sort.key == k,
                  trailing: sort.key == k ? Icon(sort.ascending ? Icons.arrow_upward : Icons.arrow_downward) : null,
                  // Picking the current key flips the direction; a new key starts in its natural one.
                  onTap: () => saveLibrarySort(
                      ref,
                      sort.key == k
                          ? LibrarySort(key: k, ascending: !sort.ascending)
                          : LibrarySort(key: k, ascending: k == LibrarySortKey.title)),
                ),
            ]),
          );
        }),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sort = ref.watch(librarySortProvider).value ?? const LibrarySort();
    final library = ref.watch(libraryProvider).whenData((l) => sortLibrary(l, sort));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Library'),
        actions: [
          IconButton(icon: const Icon(Icons.sort), tooltip: 'Sort', onPressed: () => _pickSort(context, ref)),
          IconButton(icon: const Icon(Icons.search), tooltip: 'Search', onPressed: () => context.push(librarySearchLocation)),
          ListenableBuilder(
            listenable: ref.watch(servicesProvider).updater,
            builder: (context, _) => IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Update library',
              onPressed: ref.read(servicesProvider).updater.running ? null : () => _update(ref),
            ),
          ),
        ],
      ),
      body: library.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (novels) => novels.isEmpty
            ? Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('Your library is empty.'),
                  const SizedBox(height: 8),
                  FilledButton(onPressed: () => context.go('/browse'), child: const Text('Browse sources')),
                ]),
              )
            : RefreshIndicator(onRefresh: () => _update(ref), child: LibraryGrid(novels: novels, missingSources: _missingSources(ref))),
      ),
    );
  }
}

/// The library as a grid of covers, with an optional footer after it.
class LibraryGrid extends StatelessWidget {
  const LibraryGrid({super.key, required this.novels, this.footer, this.missingSources = const {}});
  final List<LibraryNovel> novels;

  /// Plugin ids of sources that aren't installed: their novels are marked.
  final Set<String> missingSources;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) => CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(8),
              sliver: SliverNovelGrid(
                columns: gridColumns(c.maxWidth),
                itemCount: novels.length,
                itemBuilder: (_, i) {
                  final n = novels[i];
                  return NovelTile(
                    title: n.novel.customName ?? n.novel.name,
                    badge: n.unread > 0 ? '${n.unread}' : null,
                    sourceMissing: missingSources.contains(n.novel.pluginId),
                    cover: Cover(url: n.novel.customCover ?? n.novel.cover, pluginId: n.novel.pluginId),
                    onTap: () => context.push(novelLocation(n.novel.pluginId, n.novel.path)),
                  );
                },
              ),
            ),
            if (footer != null) SliverToBoxAdapter(child: footer),
            const SliverBottomInset(),
          ],
        ),
      );
}

/// Searches the library as you type; when nothing matches (or you want more),
/// continues in all installed sources, to find new novels to add.
class LibrarySearchScreen extends ConsumerStatefulWidget {
  const LibrarySearchScreen({super.key});

  @override
  ConsumerState<LibrarySearchScreen> createState() => _LibrarySearchScreenState();
}

class _LibrarySearchScreenState extends ConsumerState<LibrarySearchScreen> {
  var _query = '';

  void _searchEverywhere() => context.push(searchLocation(_query.trim()));

  @override
  Widget build(BuildContext context) {
    final sort = ref.watch(librarySortProvider).value ?? const LibrarySort();
    final all = sortLibrary(ref.watch(libraryProvider).value ?? const <LibraryNovel>[], sort);
    final query = _query.trim();
    final found = filterLibrary(all, query);
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(hintText: 'Search your library', border: InputBorder.none),
          onChanged: (v) => setState(() => _query = v),
          // The keyboard's search key: nothing here? look everywhere.
          onSubmitted: (v) {
            if (v.trim().isNotEmpty && filterLibrary(all, v).isEmpty) _searchEverywhere();
          },
        ),
      ),
      body: query.isEmpty
          ? const Center(child: Text('Search by title or author.'))
          : found.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('Nothing in your library matches "$query".', textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                          icon: const Icon(Icons.travel_explore), label: const Text('Search all sources'), onPressed: _searchEverywhere),
                    ]),
                  ),
                )
              : LibraryGrid(
                  novels: found,
                  missingSources: _missingSources(ref),
                  footer: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    child: TextButton.icon(
                      icon: const Icon(Icons.travel_explore),
                      label: Text('Search all sources for "$query"', overflow: TextOverflow.ellipsis),
                      onPressed: _searchEverywhere,
                    ),
                  ),
                ),
    );
  }
}

/// The sources of library novels that aren't installed. Empty until the
/// installed list is known, so nothing is marked wrongly while loading.
Set<String> _missingSources(WidgetRef ref) {
  final installed = ref.watch(installedPluginsProvider).value;
  if (installed == null) return const {};
  final have = {for (final p in installed) p.pluginId};
  return {
    for (final l in ref.watch(libraryProvider).value ?? const <LibraryNovel>[])
      if (!have.contains(l.novel.pluginId)) l.novel.pluginId,
  };
}
