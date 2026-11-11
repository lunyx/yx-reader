import 'dart:convert';

import 'package:drift/drift.dart';

import '../database.dart';
import '../tables/library.dart';
import '../tables/sources.dart';

part 'settings_dao.g.dart';

/// App settings and per-novel settings, stored as JSON values.
@DriftAccessor(tables: [Setting, NovelSetting])
class SettingsDao extends DatabaseAccessor<AppDatabase> with _$SettingsDaoMixin {
  SettingsDao(super.db);

  Future<Object?> getSetting(String key) async {
    final row = await (select(setting)..where((s) => s.key.equals(key))).getSingleOrNull();
    return row == null ? null : jsonDecode(row.value);
  }

  Stream<Object?> watchSetting(String key) => (select(setting)..where((s) => s.key.equals(key)))
      .watchSingleOrNull()
      .map((r) => r == null ? null : jsonDecode(r.value));

  /// [value] must be JSON-encodable; null removes the setting.
  Future<void> setSetting(String key, Object? value) async {
    if (value == null) {
      await (delete(setting)..where((s) => s.key.equals(key))).go();
      return;
    }
    await into(setting).insertOnConflictUpdate(
        SettingCompanion.insert(key: key, value: jsonEncode(value), updatedAt: db.now()));
  }

  Future<Map<String, Object?>> novelSettings(String novelId) async => {
        for (final r in await (select(novelSetting)..where((s) => s.novelId.equals(novelId))).get())
          r.key: jsonDecode(r.value),
      };

  Stream<Object?> watchNovelSetting(String novelId, String key) =>
      (select(novelSetting)..where((s) => s.novelId.equals(novelId) & s.key.equals(key)))
          .watchSingleOrNull()
          .map((r) => r == null ? null : jsonDecode(r.value));

  /// One key across all novels: novel id to value.
  Stream<Map<String, Object?>> watchNovelSettingValues(String key) =>
      (select(novelSetting)..where((s) => s.key.equals(key))).watch().map((rows) => {for (final r in rows) r.novelId: jsonDecode(r.value)});

  Future<void> setNovelSetting(String novelId, String key, Object? value) async {
    if (value == null) {
      await (delete(novelSetting)..where((s) => s.novelId.equals(novelId) & s.key.equals(key))).go();
      return;
    }
    await into(novelSetting).insertOnConflictUpdate(NovelSettingCompanion.insert(
        novelId: novelId, key: key, value: jsonEncode(value), updatedAt: db.now()));
  }
}
