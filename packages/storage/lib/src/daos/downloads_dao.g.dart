// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'downloads_dao.dart';

// ignore_for_file: type=lint
mixin _$DownloadsDaoMixin on DatabaseAccessor<AppDatabase> {
  $NovelTable get novel => attachedDatabase.novel;
  $DownloadTable get download => attachedDatabase.download;
  $ChapterStateTable get chapterState => attachedDatabase.chapterState;
  $SavedImageTable get savedImage => attachedDatabase.savedImage;
  $ChapterImageTable get chapterImage => attachedDatabase.chapterImage;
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
  $$SavedImageTableTableManager get savedImage =>
      $$SavedImageTableTableManager(_db.attachedDatabase, _db.savedImage);
  $$ChapterImageTableTableManager get chapterImage =>
      $$ChapterImageTableTableManager(_db.attachedDatabase, _db.chapterImage);
}
