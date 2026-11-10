import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:storage/storage.dart';

import '../core/services.dart';
import '../core/widgets.dart';
import '../router.dart';
import '../settings/app_settings.dart';
import '../sources/browse_source_screen.dart';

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

class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  Future<void> _update(WidgetRef ref) =>
      ref.read(servicesProvider).updater.run(ref.read(updateSettingsProvider).value ?? const UpdateSettings());

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(libraryProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Library'),
        actions: [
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
            : RefreshIndicator(onRefresh: () => _update(ref), child: LibraryGrid(novels: novels)),
      ),
    );
  }
}

/// The library as a grid of covers, with an optional footer after it.
class LibraryGrid extends StatelessWidget {
  const LibraryGrid({super.key, required this.novels, this.footer});
  final List<LibraryNovel> novels;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) => CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(8),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: gridColumns(c.maxWidth),
                  childAspectRatio: 0.62,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                delegate: SliverChildBuilderDelegate(
                  childCount: novels.length,
                  (_, i) {
                    final n = novels[i];
                    return NovelTile(
                      title: n.novel.customName ?? n.novel.name,
                      badge: n.unread > 0 ? '${n.unread}' : null,
                      cover: Cover(url: n.novel.customCover ?? n.novel.cover, pluginId: n.novel.pluginId),
                      onTap: () => context.push(novelLocation(n.novel.pluginId, n.novel.path)),
                    );
                  },
                ),
              ),
            ),
            if (footer != null) SliverToBoxAdapter(child: footer),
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
    final all = ref.watch(libraryProvider).value ?? const <LibraryNovel>[];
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
