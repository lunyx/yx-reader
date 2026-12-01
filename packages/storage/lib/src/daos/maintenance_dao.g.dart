// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'maintenance_dao.dart';

// ignore_for_file: type=lint
mixin _$MaintenanceDaoMixin on DatabaseAccessor<AppDatabase> {
  $NovelTable get novel => attachedDatabase.novel;
  $ChapterTable get chapter => attachedDatabase.chapter;
  $ChapterStateTable get chapterState => attachedDatabase.chapterState;
  $DownloadTable get download => attachedDatabase.download;
  MaintenanceDaoManager get managers => MaintenanceDaoManager(this);
}

class MaintenanceDaoManager {
  final _$MaintenanceDaoMixin _db;
  MaintenanceDaoManager(this._db);
  $$NovelTableTableManager get novel =>
      $$NovelTableTableManager(_db.attachedDatabase, _db.novel);
  $$ChapterTableTableManager get chapter =>
      $$ChapterTableTableManager(_db.attachedDatabase, _db.chapter);
  $$ChapterStateTableTableManager get chapterState =>
      $$ChapterStateTableTableManager(_db.attachedDatabase, _db.chapterState);
  $$DownloadTableTableManager get download =>
      $$DownloadTableTableManager(_db.attachedDatabase, _db.download);
}
