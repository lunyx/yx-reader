import 'package:drift/drift.dart';

import '../database.dart';
import '../tables/sources.dart';

part 'sources_dao.g.dart';

/// Plugin repositories and installed plugins.
@DriftAccessor(tables: [Repository, InstalledPlugin, LocalVolume, BookFolder])
class SourcesDao extends DatabaseAccessor<AppDatabase> with _$SourcesDaoMixin {
  SourcesDao(super.db);

  Stream<List<RepositoryRow>> watchRepositories() => (select(repository)
        ..where((r) => r.deletedAt.isNull())
        ..orderBy([(r) => OrderingTerm.asc(r.addedAt)]))
      .watch();

  /// Adds a repository (or restores a removed one).
  Future<void> addRepository(String url) {
    final now = db.now();
    return into(repository).insert(
      RepositoryCompanion.insert(url: url, addedAt: now, updatedAt: now),
      onConflict: DoUpdate((_) => RepositoryCompanion(
            enabled: const Value(true),
            deletedAt: const Value(null),
            addedAt: Value(now),
            updatedAt: Value(now),
          )),
    );
  }

  Future<void> setRepositoryEnabled(String url, bool enabled) => (update(repository)..where((r) => r.url.equals(url)))
      .write(RepositoryCompanion(enabled: Value(enabled), updatedAt: Value(db.now())));

  Future<void> removeRepository(String url) {
    final now = db.now();
    return (update(repository)..where((r) => r.url.equals(url)))
        .write(RepositoryCompanion(deletedAt: Value(now), updatedAt: Value(now)));
  }

  Stream<List<InstalledPluginRow>> watchInstalledPlugins() => (select(installedPlugin)
        ..where((p) => p.deletedAt.isNull())
        ..orderBy([(p) => OrderingTerm.asc(p.name)]))
      .watch();

  Future<InstalledPluginRow?> installedPluginById(String pluginId) => (select(installedPlugin)
        ..where((p) => p.pluginId.equals(pluginId) & p.deletedAt.isNull()))
      .getSingleOrNull();

  /// Installs or updates a plugin.
  Future<void> savePlugin({
    required String pluginId,
    required String name,
    required String version,
    required String code,
    String? repositoryUrl,
    String? lang,
    String? site,
    String? iconUrl,
    String? customJs,
    String? customCss,
  }) {
    final now = db.now();
    final row = InstalledPluginCompanion.insert(
      pluginId: pluginId,
      name: name,
      version: version,
      code: code,
      repositoryUrl: Value(repositoryUrl),
      lang: Value(lang),
      site: Value(site),
      iconUrl: Value(iconUrl),
      customJs: Value(customJs),
      customCss: Value(customCss),
      installedAt: now,
      updatedAt: now,
    );
    return into(installedPlugin).insert(row,
        onConflict: DoUpdate((_) => row.copyWith(installedAt: const Value.absent(), deletedAt: const Value(null))));
  }

  /// Uninstalls a plugin: tombstone for sync, code dropped.
  Future<void> uninstallPlugin(String pluginId) {
    final now = db.now();
    return (update(installedPlugin)..where((p) => p.pluginId.equals(pluginId)))
        .write(InstalledPluginCompanion(code: const Value(''), deletedAt: Value(now), updatedAt: Value(now)));
  }

  // --- Book folders ---

  Stream<List<BookFolderRow>> watchBookFolders() =>
      (select(bookFolder)..orderBy([(f) => OrderingTerm.asc(f.position), (f) => OrderingTerm.asc(f.id)])).watch();

  Future<List<BookFolderRow>> bookFolders() =>
      (select(bookFolder)..orderBy([(f) => OrderingTerm.asc(f.position), (f) => OrderingTerm.asc(f.id)])).get();

  Future<BookFolderRow?> bookFolderById(String id) => (select(bookFolder)..where((f) => f.id.equals(id))).getSingleOrNull();

  /// Adds or replaces a book folder.
  Future<void> saveBookFolder(BookFolderCompanion row) => into(bookFolder).insertOnConflictUpdate(row);

  /// Removes a book folder and what was read of its files. Library entries
  /// and progress are not touched.
  Future<void> deleteBookFolder(String id) => transaction(() async {
        await (delete(localVolume)..where((v) => v.folderId.equals(id))).go();
        await (delete(bookFolder)..where((f) => f.id.equals(id))).go();
      });

  /// The position after the last folder.
  Future<int> nextBookFolderPosition() async =>
      (await customSelect('SELECT COALESCE(MAX(position) + 1, 0) AS n FROM book_folder', readsFrom: {bookFolder}).getSingle()).read<int>('n');

  // --- Book folders: volumes seen in a novel's folder ---

  Future<List<LocalVolumeRow>> localVolumes(String folderId, String novelFolder) =>
      (select(localVolume)..where((v) => v.folderId.equals(folderId) & v.novelFolder.equals(novelFolder))).get();

  Future<void> saveLocalVolume(LocalVolumeRow row) => into(localVolume).insertOnConflictUpdate(row);

  Future<int> localVolumeCount() async =>
      (await customSelect('SELECT COUNT(*) AS n FROM local_volume', readsFrom: {localVolume}).getSingle()).read<int>('n');

  /// Forgets every volume any book folder has read (fingerprints and parsed books).
  Future<void> clearLocalVolumes() => delete(localVolume).go();

  Future<void> deleteLocalVolume(String folderId, String novelFolder, String fileName) =>
      (delete(localVolume)..where((v) => v.folderId.equals(folderId) & v.novelFolder.equals(novelFolder) & v.fileName.equals(fileName))).go();

  /// Marks volumes missing (their file is gone) or present again; the rows stay.
  Future<void> setLocalVolumesMissing(String folderId, String novelFolder, Iterable<String> fileNames, {required bool missing}) =>
      (update(localVolume)..where((v) => v.folderId.equals(folderId) & v.novelFolder.equals(novelFolder) & v.fileName.isIn(fileNames)))
          .write(LocalVolumeCompanion(missing: Value(missing)));
}
