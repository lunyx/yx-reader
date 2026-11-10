// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'downloads_dao.dart';

// ignore_for_file: type=lint
mixin _$DownloadsDaoMixin on DatabaseAccessor<AppDatabase> {
  $NovelTable get novel => attachedDatabase.novel;
  $DownloadTable get download => attachedDatabase.download;
  $ChapterStateTable get chapterState => attachedDatabase.chapterState;
  DownloadsDaoManager get managers => DownloadsDaoManager(this);
}

class DownloadsDaoManager {
  final _$DownloadsDaoMixin _db;
  DownloadsDaoManager(this._db);
  $$NovelTableTableManager get novel =>
      $$NovelTableTableManager(_db.attachedDatabase, _db.novel);
  $$DownloadTableTableManager get download =>
      $$DownloadTableTableManager(_db.attachedDatabase, _db.download);
  $$ChapterStateTableTableManager get chapterState =>
      $$ChapterStateTableTableManager(_db.attachedDatabase, _db.chapterState);
}
