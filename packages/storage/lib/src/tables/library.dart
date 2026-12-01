import 'package:drift/drift.dart';

import '../converters.dart';

/// A novel you've opened or added, bound to its current source.
@TableIndex.sql('CREATE UNIQUE INDEX novel_source ON novel (plugin_id, path) WHERE deleted_at IS NULL')
@TableIndex.sql('CREATE INDEX novel_library ON novel (in_library) WHERE deleted_at IS NULL')
@DataClassName('NovelRow')
class Novel extends Table {
  TextColumn get id => text()();
  TextColumn get pluginId => text()();
  TextColumn get path => text()();
  TextColumn get name => text()();
  TextColumn get cover => text().nullable()();
  TextColumn get summary => text().nullable()();
  TextColumn get author => text().nullable()();
  TextColumn get artist => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('Unknown'))();
  TextColumn get genres => text().map(const StringList()).withDefault(const Constant('[]'))();
  TextColumn get customName => text().nullable()();
  TextColumn get customCover => text().nullable()();
  BoolColumn get inLibrary => boolean().withDefault(const Constant(false))();
  IntColumn get addedAt => integer().map(const EpochMs()).nullable()();
  IntColumn get totalPages => integer().nullable()();
  IntColumn get fetchedAt => integer().map(const EpochMs()).nullable()();
  IntColumn get createdAt => integer().map(const EpochMs())();
  IntColumn get updatedAt => integer().map(const EpochMs())();
  IntColumn get deletedAt => integer().map(const EpochMs()).nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// What you did per chapter, keyed by path so chapter-list refreshes can't touch it.
@TableIndex(name: 'chapter_state_recent', columns: {#novelId, #lastReadAt})
@TableIndex.sql('CREATE INDEX chapter_state_history ON chapter_state (last_read_at) WHERE last_read_at IS NOT NULL')
@DataClassName('ChapterStateRow')
class ChapterState extends Table {
  TextColumn get novelId => text().references(Novel, #id, onDelete: KeyAction.cascade)();
  TextColumn get chapterPath => text()();
  BoolColumn get read => boolean().withDefault(const Constant(false))();
  BoolColumn get bookmark => boolean().withDefault(const Constant(false))();
  IntColumn get posOffset => integer().nullable()();
  IntColumn get posLength => integer().nullable()();
  TextColumn get posPrefix => text().nullable()();
  TextColumn get posSuffix => text().nullable()();
  IntColumn get posVersion => integer().nullable()();
  IntColumn get lastReadAt => integer().map(const EpochMs()).nullable()();
  IntColumn get timeSpentMs => integer().withDefault(const Constant(0))();
  BoolColumn get orphaned => boolean().withDefault(const Constant(false))();
  IntColumn get updatedAt => integer().map(const EpochMs())();

  @override
  Set<Column> get primaryKey => {novelId, chapterPath};
}

/// Per-novel preferences, one row per setting so each syncs on its own.
@DataClassName('NovelSettingRow')
class NovelSetting extends Table {
  TextColumn get novelId => text().references(Novel, #id, onDelete: KeyAction.cascade)();
  TextColumn get key => text()();
  TextColumn get value => text()(); // JSON
  IntColumn get updatedAt => integer().map(const EpochMs())();

  @override
  Set<Column> get primaryKey => {novelId, key};
}

@TableIndex.sql('CREATE UNIQUE INDEX category_name ON category (name) WHERE deleted_at IS NULL')
@DataClassName('CategoryRow')
class Category extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get sort => integer()();

  /// Novels in this category are left out of library updates (e.g. Dropped, Archive).
  BoolColumn get excludeFromUpdates => boolean().withDefault(const Constant(false))();
  IntColumn get createdAt => integer().map(const EpochMs())();
  IntColumn get updatedAt => integer().map(const EpochMs())();
  IntColumn get deletedAt => integer().map(const EpochMs()).nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('NovelCategoryRow')
class NovelCategory extends Table {
  TextColumn get novelId => text().references(Novel, #id, onDelete: KeyAction.cascade)();
  TextColumn get categoryId => text().references(Category, #id, onDelete: KeyAction.cascade)();
  IntColumn get updatedAt => integer().map(const EpochMs())();
  IntColumn get deletedAt => integer().map(const EpochMs()).nullable()();

  @override
  Set<Column> get primaryKey => {novelId, categoryId};
}
