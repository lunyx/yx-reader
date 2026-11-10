// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'updates_dao.dart';

// ignore_for_file: type=lint
mixin _$UpdatesDaoMixin on DatabaseAccessor<AppDatabase> {
  $NovelTable get novel => attachedDatabase.novel;
  $UpdateLogTable get updateLog => attachedDatabase.updateLog;
  $ChapterTable get chapter => attachedDatabase.chapter;
  $ChapterStateTable get chapterState => attachedDatabase.chapterState;
  UpdatesDaoManager get managers => UpdatesDaoManager(this);
}

class UpdatesDaoManager {
  final _$UpdatesDaoMixin _db;
  UpdatesDaoManager(this._db);
  $$NovelTableTableManager get novel =>
      $$NovelTableTableManager(_db.attachedDatabase, _db.novel);
  $$UpdateLogTableTableManager get updateLog =>
      $$UpdateLogTableTableManager(_db.attachedDatabase, _db.updateLog);
  $$ChapterTableTableManager get chapter =>
      $$ChapterTableTableManager(_db.attachedDatabase, _db.chapter);
  $$ChapterStateTableTableManager get chapterState =>
      $$ChapterStateTableTableManager(_db.attachedDatabase, _db.chapterState);
}
