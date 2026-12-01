// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'settings_dao.dart';

// ignore_for_file: type=lint
mixin _$SettingsDaoMixin on DatabaseAccessor<AppDatabase> {
  $SettingTable get setting => attachedDatabase.setting;
  $NovelTable get novel => attachedDatabase.novel;
  $NovelSettingTable get novelSetting => attachedDatabase.novelSetting;
  SettingsDaoManager get managers => SettingsDaoManager(this);
}

class SettingsDaoManager {
  final _$SettingsDaoMixin _db;
  SettingsDaoManager(this._db);
  $$SettingTableTableManager get setting =>
      $$SettingTableTableManager(_db.attachedDatabase, _db.setting);
  $$NovelTableTableManager get novel =>
      $$NovelTableTableManager(_db.attachedDatabase, _db.novel);
  $$NovelSettingTableTableManager get novelSetting =>
      $$NovelSettingTableTableManager(_db.attachedDatabase, _db.novelSetting);
}
