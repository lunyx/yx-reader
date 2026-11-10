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
            : RefreshIndicator(
                onRefresh: () => _update(ref),
                child: LayoutBuilder(
                builder: (context, c) => GridView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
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
                      cover: Cover(url: n.novel.customCover ?? n.novel.cover, pluginId: n.novel.pluginId),
                      onTap: () => context.push(novelLocation(n.novel.pluginId, n.novel.path)),
                    );
                  },
                ),
              ),
              ),
      ),
    );
  }
}
