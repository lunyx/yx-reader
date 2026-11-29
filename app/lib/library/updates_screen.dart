import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:storage/storage.dart';

import '../core/services.dart';
import '../core/widgets.dart';
import '../router.dart';
import '../book_folders/book_folder_source.dart' show isBookFolder;
import '../novel/sections.dart';
import 'library_updater.dart';
import '../settings/app_settings.dart';

final updatesProvider =
    StreamProvider<List<UpdateEntry>>((ref) => ref.watch(servicesProvider).db.updatesDao.watchUpdates());

/// One novel's new chapters on one day.
class NovelUpdates {
  NovelUpdates(this.novel, this.entries);
  final NovelRow novel;
  final List<UpdateEntry> entries;

  bool get allRead => entries.every((e) => e.read);

  /// Where a tap goes: the first unread new chapter, else the first.
  UpdateEntry get target => entries.firstWhere((e) => !e.read, orElse: () => entries.first);
}

/// A day's updates, one group per novel.
class UpdateDay {
  UpdateDay(this.label, this.groups);
  final String label;
  final List<NovelUpdates> groups;
}

/// Groups newest-first [entries] by local day, then by novel (keeping order).
List<UpdateDay> groupUpdates(List<UpdateEntry> entries, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final days = <DateTime, Map<String, List<UpdateEntry>>>{};
  for (final e in entries) {
    final t = e.foundAt.toLocal();
    days.putIfAbsent(DateTime(t.year, t.month, t.day), () => {}).putIfAbsent(e.novel.id, () => []).add(e);
  }
  return [
    for (final MapEntry(key: day, value: novels) in days.entries)
      UpdateDay(_dayLabel(day, today), [for (final list in novels.values) NovelUpdates(list.first.novel, list)]),
  ];
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String _dayLabel(DateTime day, DateTime today) {
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  final base = '${_weekdays[day.weekday - 1]}, ${_months[day.month - 1]} ${day.day}';
  return day.year == today.year ? base : '$base, ${day.year}';
}

/// Chapters found by library updates, by day. Pull down to check the library.
class UpdatesScreen extends ConsumerWidget {
  const UpdatesScreen({super.key});

  Future<void> _check(WidgetRef ref) async {
    final services = ref.read(servicesProvider);
    final settings = ref.read(updateSettingsProvider).value ?? const UpdateSettings();
    await services.updater.run(settings, manual: true);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final updater = ref.watch(servicesProvider).updater;
    final updates = ref.watch(updatesProvider);
    return ListenableBuilder(
      listenable: updater,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: const Text('Updates'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Update library',
              onPressed: updater.running ? null : () => _check(ref),
            ),
            PopupMenuButton<String>(
              onSelected: (_) => ref.read(servicesProvider).db.updatesDao.clear(),
              itemBuilder: (_) => const [PopupMenuItem(value: 'clear', child: Text('Clear updates'))],
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: () => _check(ref),
          child: updates.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('$e')),
            data: (entries) {
              final days = groupUpdates(entries, DateTime.now());
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  if (updater.running) _Progress(updater: updater),
                  if (days.isEmpty && !updater.running)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Text(
                        'No new chapters yet.\n\nPull down, or tap refresh, to check your library for new chapters.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  for (final day in days) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                      child: Text(day.label, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
                    ),
                    for (final g in day.groups) _NovelRow(group: g),
                  ],
                  const SizedBox(height: 24),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.updater});
  final LibraryUpdater updater;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 0),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                [
                  'Checking ${updater.currentName ?? '…'}',
                  '${updater.done} of ${updater.total}',
                  if (updater.newChapters > 0) '${updater.newChapters} new',
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 4),
              LinearProgressIndicator(value: updater.total == 0 ? null : updater.done / updater.total),
            ]),
          ),
          IconButton(icon: const Icon(Icons.close), tooltip: 'Cancel update', onPressed: updater.cancel),
        ]),
      );
}

class _NovelRow extends ConsumerWidget {
  const _NovelRow({required this.group});
  final NovelUpdates group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(groupModesProvider).value?[group.novel.id];
    final defaultOn = ref.watch(chapterListSettingsProvider).value?.groupOnlineBySection ?? false;
    String label(UpdateEntry e) => chapterLabel(e.chapterName, e.section, sectionCount: e.sectionCount, mode: mode, defaultOn: defaultOn, bookFolder: isBookFolder(e.novel.pluginId));
    final n = group.novel;
    final entries = group.entries;
    final muted = group.allRead ? Theme.of(context).disabledColor : null;
    final subtitle = entries.length == 1
        ? label(entries.first)
        : '${entries.length} new chapters · ${label(entries.first)} – ${label(entries.last)}';
    return ListTile(
      leading: SizedBox(width: 40, height: 56, child: ClipRRect(borderRadius: BorderRadius.circular(4), child: Cover(url: n.customCover ?? n.cover, pluginId: n.customCover == null ? n.pluginId : null))),
      title: Text(n.customName ?? n.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted)),
      subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted)),
      onTap: () => context.push(readerLocation(n.id, group.target.chapterPath)),
      onLongPress: () => context.push(novelLocation(n.pluginId, n.path)),
    );
  }
}
