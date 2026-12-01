// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sources_dao.dart';

// ignore_for_file: type=lint
mixin _$SourcesDaoMixin on DatabaseAccessor<AppDatabase> {
  $RepositoryTable get repository => attachedDatabase.repository;
  $InstalledPluginTable get installedPlugin => attachedDatabase.installedPlugin;
  $BookFolderVolumeTable get bookFolderVolume =>
      attachedDatabase.bookFolderVolume;
  $BookFolderTable get bookFolder => attachedDatabase.bookFolder;
  SourcesDaoManager get managers => SourcesDaoManager(this);
}

class SourcesDaoManager {
  final _$SourcesDaoMixin _db;
  SourcesDaoManager(this._db);
  $$RepositoryTableTableManager get repository =>
      $$RepositoryTableTableManager(_db.attachedDatabase, _db.repository);
  $$InstalledPluginTableTableManager get installedPlugin =>
      $$InstalledPluginTableTableManager(
        _db.attachedDatabase,
        _db.installedPlugin,
      );
  $$BookFolderVolumeTableTableManager get bookFolderVolume =>
      $$BookFolderVolumeTableTableManager(
        _db.attachedDatabase,
        _db.bookFolderVolume,
      );
  $$BookFolderTableTableManager get bookFolder =>
      $$BookFolderTableTableManager(_db.attachedDatabase, _db.bookFolder);
}
