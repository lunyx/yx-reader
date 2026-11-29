import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:uuid/uuid.dart';

import 'converters.dart';
import 'daos/categories_dao.dart';
import 'daos/downloads_dao.dart';
import 'daos/library_dao.dart';
import 'daos/maintenance_dao.dart';
import 'daos/plugin_data_dao.dart';
import 'daos/settings_dao.dart';
import 'daos/sources_dao.dart';
import 'daos/updates_dao.dart';
import 'tables/library.dart';
import 'tables/local.dart';
import 'tables/sources.dart';

export 'tables/local.dart' show DownloadOrigin;

part 'database.g.dart';

typedef Clock = DateTime Function();
typedef IdGenerator = String Function();

DateTime _utcNow() => DateTime.now().toUtc();
const _uuid = Uuid();
String _uuidV7() => _uuid.v7();

/// The app's local database. All access goes through the DAOs.
@DriftDatabase(
  tables: [
    Novel,
    ChapterState,
    NovelSetting,
    Category,
    NovelCategory,
    Repository,
    InstalledPlugin,
    BookFolderVolume,
    BookFolder,
    Setting,
    Chapter,
    Download,
    SavedImage,
    ChapterImage,
    UpdateLog,
    ChapterListFetch,
    PluginStorage,
    PluginWebStorage,
    SiteSession,
  ],
  daos: [
    LibraryDao,
    CategoriesDao,
    SourcesDao,
    SettingsDao,
    DownloadsDao,
    PluginDataDao,
    MaintenanceDao,
    UpdatesDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e, {Clock clock = _utcNow, this.newId = _uuidV7}) : now = clock;

  /// Opens (or creates) the database file on a background isolate, so queries
  /// and writes never block the UI isolate.
  factory AppDatabase.open(File file, {Clock clock = _utcNow}) =>
      AppDatabase(NativeDatabase.createInBackground(file, setup: _configure), clock: clock);

  /// In-memory database for tests.
  factory AppDatabase.memory({Clock clock = _utcNow, IdGenerator newId = _uuidV7}) =>
      AppDatabase(NativeDatabase.memory(setup: _configure), clock: clock, newId: newId);

  /// Current time (UTC). Injectable for tests.
  final Clock now;

  /// New UUIDs for synced rows (v7: time-ordered, good for index locality).
  final IdGenerator newId;

  @override
  int get schemaVersion => 8;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        // One step per version; a database is never recreated, it holds reading data.
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            // v2: the Updates tab's log of chapters found by library updates.
            await m.createTable(updateLog);
            await m.createIndex(updateLogFound);
          }
          if (from < 3) {
            // v3: when each chapter list was last fetched (refresh on open).
            await m.createTable(chapterListFetch);
          }
          if (from < 4) {
            // v4: categories can be left out of library updates.
            await m.addColumn(category, category.excludeFromUpdates);
          }
          if (from < 5) {
            // v5: a chapter's `page` is now its `section`, and the list is
            // ordered by position alone (the order of the whole list).
            await m.database.customStatement('ALTER TABLE chapter RENAME COLUMN page TO section');
            await m.database.customStatement('DROP INDEX IF EXISTS chapter_order');
            await m.createIndex(chapterOrder);
          }
          if (from < 6) {
            // v6: chapter images kept for offline reading, shared between chapters.
            await m.createTable(savedImage);
            await m.createTable(chapterImage);
          }
          if (from < 7) {
            // v7: the Local source's fingerprints and parsed books (the table is
            // created as it is now; v8 renamed it and added the folder).
            await m.createTable(bookFolderVolume);
          }
          if (from < 8) {
            // v8: book folders. The Local folder's setting becomes the
            // 'local' row, and each scanned volume says which folder it is in.
            await m.createTable(bookFolder);
            if (from == 7) {
              // local_volume becomes book_folder_volume, with the folder in its key.
              await m.database.customStatement('ALTER TABLE local_volume RENAME TO book_folder_volume');
              await m.alterTable(TableMigration(bookFolderVolume, newColumns: [bookFolderVolume.folderId]));
            }
            await _moveLocalSetting();
          }
        },
      );

  /// The app's setting 'localSource' ({enabled, folderId, display}) as the
  /// book folder 'local', so the folder (and Android's permission for it) is
  /// kept. Only a folder that was chosen becomes a row.
  Future<void> _moveLocalSetting() async {
    const key = 'localSource';
    final row = await (select(setting)..where((s) => s.key.equals(key))).getSingleOrNull();
    if (row == null) return;
    Object? v;
    try {
      v = jsonDecode(row.value);
    } on FormatException {
      // not readable: nothing to keep
    }
    if (v is Map && v['folderId'] is String) {
      await into(bookFolder).insert(BookFolderCompanion.insert(
        id: 'local',
        name: 'Local',
        kind: 'device',
        location: Value(v['folderId'] as String),
        display: Value(v['display'] is String ? v['display'] as String : null),
        enabled: Value(v['enabled'] == true),
        position: 0,
      ));
    }
    await (delete(setting)..where((s) => s.key.equals(key))).go();
  }

  static void _configure(Database db) {
    db.execute('PRAGMA journal_mode = WAL');
    db.execute('PRAGMA synchronous = NORMAL');
    db.execute('PRAGMA foreign_keys = ON');
    db.execute('PRAGMA busy_timeout = 5000');
  }
}

/// Shared helper for DAOs.
extension DbTime on AppDatabase {
  int nowMs() => const EpochMs().toSql(now());
}
