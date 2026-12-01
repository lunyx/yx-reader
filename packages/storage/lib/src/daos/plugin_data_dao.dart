import 'dart:convert';

import 'package:drift/drift.dart';

import '../database.dart';
import '../tables/local.dart';

part 'plugin_data_dao.g.dart';

/// Device-local plugin data: @libs/storage items, captured web storage, and
/// captured site sessions. Never synced or exported.
@DriftAccessor(tables: [PluginStorage, PluginWebStorage, SiteSession])
class PluginDataDao extends DatabaseAccessor<AppDatabase> with _$PluginDataDaoMixin {
  PluginDataDao(super.db);

  Future<Map<String, String>> readStorage(String pluginId) async => {
        for (final r in await (select(pluginStorage)..where((s) => s.pluginId.equals(pluginId))).get()) r.key: r.item,
      };

  /// Applies storage writes in one transaction ([itemJson] null deletes).
  Future<void> writeStorage(String pluginId, Map<String, String?> changes) => batch((b) {
        changes.forEach((key, item) {
          if (item == null) {
            b.deleteWhere(pluginStorage, (s) => s.pluginId.equals(pluginId) & s.key.equals(key));
          } else {
            b.insert(pluginStorage, PluginStorageCompanion.insert(pluginId: pluginId, key: key, item: item),
                mode: InsertMode.insertOrReplace);
          }
        });
      });

  Future<({Object? local, Object? session})> readWebStorage(String pluginId) async {
    final r = await (select(pluginWebStorage)..where((w) => w.pluginId.equals(pluginId))).getSingleOrNull();
    return (
      local: r?.localStorage == null ? null : jsonDecode(r!.localStorage!),
      session: r?.sessionStorage == null ? null : jsonDecode(r!.sessionStorage!),
    );
  }

  Future<void> saveWebStorage(String pluginId, {Object? local, Object? session}) =>
      into(pluginWebStorage).insertOnConflictUpdate(PluginWebStorageCompanion.insert(
        pluginId: pluginId,
        localStorage: Value(local == null ? null : jsonEncode(local)),
        sessionStorage: Value(session == null ? null : jsonEncode(session)),
        capturedAt: db.now(),
      ));

  Future<List<SiteSessionRow>> sessionsOf(String pluginId) =>
      (select(siteSession)..where((s) => s.pluginId.equals(pluginId))).get();

  Future<void> saveSession(
          {required String pluginId,
          required String host,
          required String header,
          required String value,
          DateTime? expiresAt}) =>
      into(siteSession).insertOnConflictUpdate(SiteSessionCompanion.insert(
        pluginId: pluginId,
        host: host,
        header: header.toLowerCase(),
        value: value,
        capturedAt: db.now(),
        expiresAt: Value(expiresAt),
      ));

  Future<void> clearSessions(String pluginId) => (delete(siteSession)..where((s) => s.pluginId.equals(pluginId))).go();
}
