// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'library_dao.dart';

// ignore_for_file: type=lint
mixin _$LibraryDaoMixin on DatabaseAccessor<AppDatabase> {
  $NovelTable get novel => attachedDatabase.novel;
  $ChapterTable get chapter => attachedDatabase.chapter;
  $ChapterStateTable get chapterState => attachedDatabase.chapterState;
  $DownloadTable get download => attachedDatabase.download;
  $ChapterListFetchTable get chapterListFetch =>
      attachedDatabase.chapterListFetch;
  LibraryDaoManager get managers => LibraryDaoManager(this);
}

class LibraryDaoManager {
  final _$LibraryDaoMixin _db;
  LibraryDaoManager(this._db);
  $$NovelTableTableManager get novel =>
      $$NovelTableTableManager(_db.attachedDatabase, _db.novel);
  $$ChapterTableTableManager get chapter =>
      $$ChapterTableTableManager(_db.attachedDatabase, _db.chapter);
  $$ChapterStateTableTableManager get chapterState =>
      $$ChapterStateTableTableManager(_db.attachedDatabase, _db.chapterState);
  $$DownloadTableTableManager get download =>
      $$DownloadTableTableManager(_db.attachedDatabase, _db.download);
  $$ChapterListFetchTableTableManager get chapterListFetch =>
      $$ChapterListFetchTableTableManager(
        _db.attachedDatabase,
        _db.chapterListFetch,
      );
}
