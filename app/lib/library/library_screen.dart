import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:storage/storage.dart';

import '../core/services.dart';
import '../core/widgets.dart';
import '../router.dart';
import '../sources/browse_source_screen.dart';

final libraryProvider =
    StreamProvider<List<LibraryNovel>>((ref) => ref.watch(servicesProvider).db.libraryDao.watchLibrary());

class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(libraryProvider);
    final ua = ref.watch(servicesProvider).userAgent;
    return Scaffold(
      appBar: AppBar(title: const Text('Library')),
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
            : LayoutBuilder(
                builder: (context, c) => GridView.builder(
                  padding: const EdgeInsets.all(8),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: gridColumns(c.maxWidth),
                    childAspectRatio: 0.62,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: novels.length,
                  itemBuilder: (_, i) {
                    final n = novels[i];
                    return NovelTile(
                      title: n.novel.customName ?? n.novel.name,
                      badge: n.unread > 0 ? '${n.unread}' : null,
                      cover: Cover(url: n.novel.customCover ?? n.novel.cover, userAgent: ua),
                      onTap: () => context.push(novelLocation(n.novel.pluginId, n.novel.path)),
                    );
                  },
                ),
              ),
      ),
    );
  }
}
