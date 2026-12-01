import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:storage/storage.dart';

import '../core/services.dart';

/// A novel's chapters split by the section the source put them in (volume,
/// "Side Stories", "Chapters 1-99"). Sections are ordered by where their first
/// chapter sits in the list, so no section needs special ordering.
class ChapterSection {
  const ChapterSection(this.key, this.name, this.chapters);

  /// The stored section value (what chapters carry).
  final String key;

  /// What is shown: the section's own name, "Section 3" for a bare number.
  final String name;
  final List<ChapterWithState> chapters;
}

/// "Section 3" for a bare number, else the name as it is.
String sectionName(String key) => RegExp(r'^\d+$').hasMatch(key.trim()) ? 'Section ${key.trim()}' : key.trim();

/// The sections of [chapters] (in list order), each with its chapters in order.
List<ChapterSection> sectionsOf(List<ChapterWithState> chapters) {
  final byKey = <String, List<ChapterWithState>>{};
  for (final c in chapters) {
    (byKey[c.chapter.section] ??= []).add(c);
  }
  return [for (final e in byKey.entries) ChapterSection(e.key, sectionName(e.key), e.value)];
}

/// Whether a novel's chapter list is grouped by section.
enum GroupMode {
  followDefault('Follow default'),
  on('On'),
  off('Off');

  const GroupMode(this.label);
  final String label;
}

/// Settings > Chapter list. The default applies to online sources only.
class ChapterListSettings {
  const ChapterListSettings({this.groupOnlineBySection = false});

  /// Group online novels that have sections by default.
  final bool groupOnlineBySection;

  Map<String, Object?> toJson() => {'groupOnlineBySection': groupOnlineBySection};

  static ChapterListSettings fromJson(Object? json) => json is Map && json['groupOnlineBySection'] is bool
      ? ChapterListSettings(groupOnlineBySection: json['groupOnlineBySection'] as bool)
      : const ChapterListSettings();
}

const chapterListSettingsKey = 'chapterList';

/// The per-novel key in `novel_setting`.
const groupModeKey = 'groupBySection';

GroupMode groupModeFromJson(Object? json) => GroupMode.values.where((m) => m.name == json).firstOrNull ?? GroupMode.followDefault;

/// Whether the chapter list is grouped: never with fewer than two sections;
/// book folder novels always are (they are volumes); online novels follow their own
/// choice, else the global default.
bool isGrouped({required int sectionCount, required bool bookFolder, required GroupMode mode, required bool defaultOn}) {
  if (sectionCount < 2) return false;
  if (bookFolder) return true;
  return switch (mode) { GroupMode.on => true, GroupMode.off => false, GroupMode.followDefault => defaultOn };
}

final chapterListSettingsProvider = StreamProvider<ChapterListSettings>((ref) =>
    ref.watch(servicesProvider).db.settingsDao.watchSetting(chapterListSettingsKey).map(ChapterListSettings.fromJson));

Future<void> saveChapterListSettings(WidgetRef ref, ChapterListSettings s) =>
    ref.read(servicesProvider).db.settingsDao.setSetting(chapterListSettingsKey, s.toJson());

final groupModeProvider = StreamProvider.family<GroupMode, String>((ref, novelId) =>
    ref.watch(servicesProvider).db.settingsDao.watchNovelSetting(novelId, groupModeKey).map(groupModeFromJson));

/// What the card at the end of a novel's last chapter says, from the source's status.
String endOfNovelText(String status) => switch (status.trim().toLowerCase()) {
      'ongoing' => "You're all caught up",
      'completed' || 'publishing finished' => 'The End',
      '' || 'unknown' || 'stub' => 'No more chapters yet',
      _ => status.trim(),
    };

/// Each novel's own grouping choice (novels that never chose are absent).
final groupModesProvider = StreamProvider<Map<String, GroupMode>>((ref) => ref
    .watch(servicesProvider)
    .db
    .settingsDao
    .watchNovelSettingValues(groupModeKey)
    .map((m) => {for (final e in m.entries) e.key: groupModeFromJson(e.value)}));

/// A chapter's name for use outside the chapter list: "Volume 2 · Chapter 3"
/// when its novel is grouped, because a bare "Chapter 3" is ambiguous there.
String chapterLabel(String name, String? section,
    {required int sectionCount, required GroupMode? mode, required bool defaultOn, bool bookFolder = false}) {
  if (section == null || !isGrouped(sectionCount: sectionCount, bookFolder: bookFolder, mode: mode ?? GroupMode.followDefault, defaultOn: defaultOn)) {
    return name;
  }
  return '${sectionName(section)} · $name';
}
