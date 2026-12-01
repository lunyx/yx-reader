import 'package:drift/drift.dart';

import '../converters.dart';

@DataClassName('RepositoryRow')
class Repository extends Table {
  TextColumn get url => text()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  IntColumn get addedAt => integer().map(const EpochMs())();
  IntColumn get updatedAt => integer().map(const EpochMs())();
  IntColumn get deletedAt => integer().map(const EpochMs()).nullable()();

  @override
  Set<Column> get primaryKey => {url};
}

/// What a book folder remembers about each EPUB in a novel's folder: the
/// fingerprint it was last read at (size, modified time, SHA-256 of the
/// content) and the chapter structure read from it, so an unchanged file is
/// not opened again. Kept when the file goes missing, so progress is not lost.
@DataClassName('BookFolderVolumeRow')
class BookFolderVolume extends Table {
  /// The book folder (its source id): 'local' or 'folder:<uuid>' (v8).
  TextColumn get folderId => text().withDefault(const Constant('local'))();
  TextColumn get novelFolder => text()();
  TextColumn get fileName => text()();

  /// Bytes; -1 when the folder didn't say.
  IntColumn get size => integer()();

  /// Null when the folder didn't say.
  IntColumn get modifiedMs => integer().nullable()();
  TextColumn get sha256 => text()();

  /// The parsed book (JSON): spine, chapters, series position, cover.
  TextColumn get book => text()();
  BoolColumn get missing => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {folderId, novelFolder, fileName};
}

/// A book folder (v8): a folder of EPUBs, one subfolder per novel, on this
/// device or a WebDAV server. Its [id] is also its source id ('local' for the
/// first one, 'folder:<uuid>' after). Device-local, not synced: locations and
/// folder permissions belong to one device. A WebDAV password is kept in the
/// platform's secure storage, not here.
@DataClassName('BookFolderRow')
class BookFolder extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// 'device' or 'webdav'.
  TextColumn get kind => text()();

  /// A path or Android folder URI, or the WebDAV address (ending with '/').
  TextColumn get location => text().nullable()();

  /// Where it is, for people ("primary:Books", "books.example.lan/").
  TextColumn get display => text().nullable()();

  /// WebDAV only; null means no login.
  TextColumn get username => text().nullable()();
  BoolColumn get enabled => boolean().withDefault(const Constant(false))();

  /// Order in Repositories and Sources.
  IntColumn get position => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('InstalledPluginRow')
class InstalledPlugin extends Table {
  TextColumn get pluginId => text()();
  TextColumn get repositoryUrl => text().nullable()();
  TextColumn get name => text()();
  TextColumn get version => text()();
  TextColumn get lang => text().nullable()();
  TextColumn get site => text().nullable()();
  TextColumn get iconUrl => text().nullable()();
  TextColumn get code => text()(); // device-local, not synced
  TextColumn get customJs => text().nullable()();
  TextColumn get customCss => text().nullable()();
  IntColumn get installedAt => integer().map(const EpochMs())();
  IntColumn get updatedAt => integer().map(const EpochMs())();
  IntColumn get deletedAt => integer().map(const EpochMs()).nullable()();

  @override
  Set<Column> get primaryKey => {pluginId};
}

/// App settings with JSON values.
@DataClassName('SettingRow')
class Setting extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  IntColumn get updatedAt => integer().map(const EpochMs())();

  @override
  Set<Column> get primaryKey => {key};
}
