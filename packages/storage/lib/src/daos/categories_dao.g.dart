// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'categories_dao.dart';

// ignore_for_file: type=lint
mixin _$CategoriesDaoMixin on DatabaseAccessor<AppDatabase> {
  $CategoryTable get category => attachedDatabase.category;
  $NovelTable get novel => attachedDatabase.novel;
  $NovelCategoryTable get novelCategory => attachedDatabase.novelCategory;
  CategoriesDaoManager get managers => CategoriesDaoManager(this);
}

class CategoriesDaoManager {
  final _$CategoriesDaoMixin _db;
  CategoriesDaoManager(this._db);
  $$CategoryTableTableManager get category =>
      $$CategoryTableTableManager(_db.attachedDatabase, _db.category);
  $$NovelTableTableManager get novel =>
      $$NovelTableTableManager(_db.attachedDatabase, _db.novel);
  $$NovelCategoryTableTableManager get novelCategory =>
      $$NovelCategoryTableTableManager(_db.attachedDatabase, _db.novelCategory);
}
