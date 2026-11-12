import 'package:drift/drift.dart';

import '../converters.dart';
import 'library.dart';

/// The source's chapter list: a cache, replaced in one transaction on refresh.
@TableIndex(name: 'chapter_order', columns: {#novelId, #position})
@DataClassName('ChapterRow')
class Chapter extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get novelId => text().references(Novel, #id, onDelete: KeyAction.cascade)();
  TextColumn get path => text()();
  TextColumn get name => text()();
  RealColumn get number => real().nullable()();
  TextColumn get section => text().withDefault(const Constant('1'))();
  IntColumn get position => integer()();
  TextColumn get releaseTime => text().nullable()();
  TextColumn get scanlator => text().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
        {novelId, path},
      ];
}

/// When a novel's chapter list was last fetched from its source: a fact about
/// this device's cache (so it isn't on the synced novel table). Re-sorting the
/// stored list locally doesn't count.
@DataClassName('ChapterListFetchRow')
class ChapterListFetch extends Table {
  TextColumn get novelId => text().references(Novel, #id, onDelete: KeyAction.cascade)();
  IntColumn get fetchedAt => integer().map(const EpochMs())();

  @override
  Set<Column> get primaryKey => {novelId};
}

/// Chapters a library update found, for the Updates tab. Local: it records
/// what this device saw (not synced). Cleaned up after a while.
@TableIndex(name: 'update_log_found', columns: {#foundAt})
@DataClassName('UpdateLogRow')
class UpdateLog extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get novelId => text().references(Novel, #id, onDelete: KeyAction.cascade)();
  TextColumn get chapterPath => text()();
  IntColumn get foundAt => integer().map(const EpochMs())();

  @override
  List<Set<Column>> get uniqueKeys => [
        {novelId, chapterPath},
      ];
}

enum DownloadOrigin { manual, read }

/// Index of downloaded chapter files (gzip-compressed HTML).
@DataClassName('DownloadRow')
class Download extends Table {
  TextColumn get novelId => text().references(Novel, #id, onDelete: KeyAction.cascade)();
  TextColumn get chapterPath => text()();
  TextColumn get filePath => text()();
  IntColumn get sizeBytes => integer()();
  TextColumn get origin => textEnum<DownloadOrigin>()();
  IntColumn get downloadedAt => integer().map(const EpochMs())();

  @override
  Set<Column> get primaryKey => {novelId, chapterPath};
}

/// A chapter image kept in the app's files (named by [key], a hash of where it
/// came from), stored once and shared between chapters.
@DataClassName('SavedImageRow')
class SavedImage extends Table {
  TextColumn get key => text()();
  IntColumn get sizeBytes => integer()();

  @override
  Set<Column> get primaryKey => {key};
}

/// Which saved images a saved chapter uses. An image with no links left is deleted.
@DataClassName('ChapterImageRow')
class ChapterImage extends Table {
  TextColumn get novelId => text().references(Novel, #id, onDelete: KeyAction.cascade)();
  TextColumn get chapterPath => text()();
  TextColumn get imageKey => text()();

  @override
  Set<Column> get primaryKey => {novelId, chapterPath, imageKey};
}

@DataClassName('PluginStorageRow')
class PluginStorage extends Table {
  TextColumn get pluginId => text()();
  TextColumn get key => text()();
  TextColumn get item => text()();

  @override
  Set<Column> get primaryKey => {pluginId, key};
}

@DataClassName('PluginWebStorageRow')
class PluginWebStorage extends Table {
  TextColumn get pluginId => text()();
  TextColumn get localStorage => text().nullable()();
  TextColumn get sessionStorage => text().nullable()();
  IntColumn get capturedAt => integer().map(const EpochMs())();

  @override
  Set<Column> get primaryKey => {pluginId};
}

/// Auth headers captured from a site's own requests (session mirroring).
@DataClassName('SiteSessionRow')
class SiteSession extends Table {
  TextColumn get pluginId => text()();
  TextColumn get host => text()();
  TextColumn get header => text()();
  TextColumn get value => text()();
  IntColumn get capturedAt => integer().map(const EpochMs())();
  IntColumn get expiresAt => integer().map(const EpochMs()).nullable()();

  @override
  Set<Column> get primaryKey => {pluginId, host, header};
}
