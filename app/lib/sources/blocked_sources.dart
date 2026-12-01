import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services.dart';
import 'plugin_manager.dart';

/// Sources the user hid from the Available list (low quality, not updated).
/// They are also skipped by the search of sources that aren't installed.
const blockedSourcesKey = 'blockedSources';

final blockedSourcesProvider = StreamProvider<Set<String>>((ref) =>
    ref.watch(servicesProvider).db.settingsDao.watchSetting(blockedSourcesKey).map(parseBlocked));

Set<String> parseBlocked(Object? json) => json is List ? {for (final e in json) if (e is String) e} : <String>{};

Future<void> setSourceBlocked(WidgetRef ref, String pluginId, bool blocked) {
  final current = ref.read(blockedSourcesProvider).value ?? <String>{};
  final next = {...current};
  blocked ? next.add(pluginId) : next.remove(pluginId);
  return ref.read(servicesProvider).db.settingsDao.setSetting(blockedSourcesKey, next.toList()..sort());
}

/// The Available list order: usable sources by name, then blocked ones by name.
List<AvailablePlugin> orderAvailable(List<AvailablePlugin> all, Set<String> blocked) {
  int byName(AvailablePlugin a, AvailablePlugin b) => a.name.toLowerCase().compareTo(b.name.toLowerCase());
  return [
    ...all.where((p) => !blocked.contains(p.id)).toList()..sort(byName),
    ...all.where((p) => blocked.contains(p.id)).toList()..sort(byName),
  ];
}

/// The languages offered by [all], most common first.
List<String> languagesOf(List<AvailablePlugin> all) {
  final counts = <String, int>{};
  for (final p in all) {
    if (p.lang.isNotEmpty) counts[p.lang] = (counts[p.lang] ?? 0) + 1;
  }
  return counts.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!) != 0 ? counts[b]!.compareTo(counts[a]!) : a.compareTo(b));
}

/// Sources worth searching without installing: in [lang], not installed, not
/// blocked, one per id.
List<AvailablePlugin> searchableUninstalled(List<AvailablePlugin> all, {required String lang, required Set<String> installedIds, required Set<String> blocked}) {
  final seen = <String>{};
  return [
    for (final p in all)
      if (p.lang == lang && !installedIds.contains(p.id) && !blocked.contains(p.id) && seen.add(p.id)) p,
  ];
}
