import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:storage/storage.dart';

import '../core/services.dart';
import '../core/widgets.dart';
import '../book_folders/book_folder_source.dart' show isBookFolder;
import '../novel/sections.dart';
import '../router.dart';

final historyProvider =
    StreamProvider<List<HistoryEntry>>((ref) => ref.watch(servicesProvider).db.libraryDao.watchHistory());

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyProvider).value ?? const <HistoryEntry>[];
    final modes = ref.watch(groupModesProvider).value ?? const <String, GroupMode>{};
    final defaultOn = ref.watch(chapterListSettingsProvider).value?.groupOnlineBySection ?? false;
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: history.isEmpty
          ? const Center(child: Text('Nothing read yet.'))
          : ListView.builder(
              itemCount: history.length,
              itemBuilder: (_, i) {
                final h = history[i];
                return ListTile(
                  leading: SizedBox(width: 40, height: 60, child: ClipRRect(borderRadius: BorderRadius.circular(4), child: Cover(url: h.novel.cover, pluginId: h.novel.pluginId))),
                  title: Text(h.novel.customName ?? h.novel.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                      '${h.chapterName == null ? h.state.chapterPath : chapterLabel(h.chapterName!, h.section, sectionCount: h.sectionCount, mode: modes[h.novel.id], defaultOn: defaultOn, bookFolder: isBookFolder(h.novel.pluginId))} · ${_ago(h.state.lastReadAt!)}', maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () => context.push(readerLocation(h.novel.id, h.state.chapterPath, atTts: true)),
                  trailing: IconButton(
                    icon: const Icon(Icons.info_outline),
                    onPressed: () => context.push(novelLocation(h.novel.pluginId, h.novel.path)),
                  ),
                );
              },
            ),
    );
  }

  static String _ago(DateTime t) {
    final d = DateTime.now().toUtc().difference(t);
    if (d.inMinutes < 1) return 'just now';
    if (d.inHours < 1) return '${d.inMinutes} min ago';
    if (d.inDays < 1) return '${d.inHours} h ago';
    return '${d.inDays} d ago';
  }
}
