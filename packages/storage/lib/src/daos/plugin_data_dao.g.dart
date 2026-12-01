// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'plugin_data_dao.dart';

// ignore_for_file: type=lint
mixin _$PluginDataDaoMixin on DatabaseAccessor<AppDatabase> {
  $PluginStorageTable get pluginStorage => attachedDatabase.pluginStorage;
  $PluginWebStorageTable get pluginWebStorage =>
      attachedDatabase.pluginWebStorage;
  $SiteSessionTable get siteSession => attachedDatabase.siteSession;
  PluginDataDaoManager get managers => PluginDataDaoManager(this);
}

class PluginDataDaoManager {
  final _$PluginDataDaoMixin _db;
  PluginDataDaoManager(this._db);
  $$PluginStorageTableTableManager get pluginStorage =>
      $$PluginStorageTableTableManager(_db.attachedDatabase, _db.pluginStorage);
  $$PluginWebStorageTableTableManager get pluginWebStorage =>
      $$PluginWebStorageTableTableManager(
        _db.attachedDatabase,
        _db.pluginWebStorage,
      );
  $$SiteSessionTableTableManager get siteSession =>
      $$SiteSessionTableTableManager(_db.attachedDatabase, _db.siteSession);
}
