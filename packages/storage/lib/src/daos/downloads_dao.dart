import 'package:drift/drift.dart';

import '../converters.dart';
import '../database.dart';
import '../tables/library.dart';
import '../tables/local.dart';

part 'downloads_dao.g.dart';

/// One novel's stored chapters and reading progress, for the storage screen.
typedef NovelDownloadUsage = ({
  String novelId,
  String name,
  String pluginId,
  String path,
  int chapters,
  int bytes,
  int manualChapters,
  int readChapters,
  bool hasProgress,
});

/// Index of downloaded chapter files. The files themselves are managed by the
/// app's download service.
@DriftAccessor(tables: [Download, Novel, ChapterState, SavedImage, ChapterImage])
class DownloadsDao extends DatabaseAccessor<AppDatabase> with _$DownloadsDaoMixin {
  DownloadsDao(super.db);

  /// Records a download. A manual download is never downgraded to 'read'.
  Future<void> recordDownload({
    required String novelId,
    required String chapterPath,
    required String filePath,
    required int sizeBytes,
    required DownloadOrigin origin,
  }) {
    final row = DownloadCompanion.insert(
      novelId: novelId,
      chapterPath: chapterPath,
      filePath: filePath,
      sizeBytes: sizeBytes,
      origin: origin,
      downloadedAt: db.now(),
    );
    return into(download).insert(row,
        onConflict: DoUpdate((old) => row.copyWith(
              origin: origin == DownloadOrigin.manual ? const Value(DownloadOrigin.manual) : const Value.absent(),
            )));
  }

  Future<DownloadRow?> downloadOf(String novelId, String chapterPath) => (select(download)
        ..where((d) => d.novelId.equals(novelId) & d.chapterPath.equals(chapterPath)))
      .getSingleOrNull();

  Future<List<DownloadRow>> downloadsOf(String novelId) =>
      (select(download)..where((d) => d.novelId.equals(novelId))).get();

  /// Marks existing downloads as manual, so storage-limit eviction keeps them.
  Future<void> markManual(String novelId, Iterable<String> chapterPaths) =>
      (update(download)..where((d) => d.novelId.equals(novelId) & d.chapterPath.isIn(chapterPaths)))
          .write(const DownloadCompanion(origin: Value(DownloadOrigin.manual)));

  /// Removes the entries of saved chapters, and their image links (the image
  /// files themselves are removed by the image store's sweep).
  Future<void> removeDownloads(String novelId, Iterable<String> chapterPaths) => transaction(() async {
        await (delete(chapterImage)..where((i) => i.novelId.equals(novelId) & i.chapterPath.isIn(chapterPaths))).go();
        await (delete(download)..where((d) => d.novelId.equals(novelId) & d.chapterPath.isIn(chapterPaths))).go();
      });

  // --- chapter images ---

  Future<SavedImageRow?> savedImageOf(String key) => (select(savedImage)..where((i) => i.key.equals(key))).getSingleOrNull();

  Future<void> recordImage(String key, int sizeBytes) =>
      into(savedImage).insertOnConflictUpdate(SavedImageCompanion.insert(key: key, sizeBytes: sizeBytes));

  Future<void> linkImages(String novelId, String chapterPath, Iterable<String> keys) => batch((b) => b.insertAll(
        chapterImage,
        [for (final k in keys) ChapterImageCompanion.insert(novelId: novelId, chapterPath: chapterPath, imageKey: k)],
        mode: InsertMode.insertOrIgnore,
      ));

  Future<List<SavedImageRow>> allImages() => select(savedImage).get();

  /// Saved images no chapter uses any more.
  Future<List<SavedImageRow>> unlinkedImages() => customSelect(
        'SELECT i.* FROM saved_image i WHERE NOT EXISTS (SELECT 1 FROM chapter_image c WHERE c.image_key = i.key)',
        readsFrom: {savedImage, chapterImage},
      ).asyncMap((r) => savedImage.mapFromRow(r)).get();

  Future<void> removeImages(Iterable<String> keys) => (delete(savedImage)..where((i) => i.key.isIn(keys))).go();

  /// Bytes of saved images, in total.
  Future<int> imageBytes() async =>
      (await customSelect('SELECT COALESCE(SUM(size_bytes), 0) AS n FROM saved_image', readsFrom: {savedImage}).getSingle()).read<int>('n');

  /// Saved-as-read chapters of novels not in the library that were saved
  /// before [cutoff] and whose novel hasn't been read since: they are only a
  /// cache and are fetched again if opened. Manual downloads are never returned.
  Future<List<DownloadRow>> staleSavedOutsideLibrary(DateTime cutoff) {
    final ms = const EpochMs().toSql(cutoff);
    return customSelect(
      "SELECT d.* FROM download d JOIN novel n ON n.id = d.novel_id "
      "WHERE d.origin = 'read' AND n.in_library = 0 AND d.downloaded_at < ? "
      'AND COALESCE((SELECT MAX(s.last_read_at) FROM chapter_state s WHERE s.novel_id = d.novel_id), 0) < ?',
      variables: [Variable.withInt(ms), Variable.withInt(ms)],
      readsFrom: {download, novel, chapterState},
    ).asyncMap((r) => download.mapFromRow(r)).get();
  }

  Future<List<DownloadRow>> allDownloads() => select(download).get();

  /// Novels with stored chapters or reading progress: counts and sizes,
  /// largest first, then by name.
  Future<List<NovelDownloadUsage>> usageByNovel() => customSelect(
        'SELECT * FROM (SELECT n.id AS novel_id, COALESCE(n.custom_name, n.name) AS name, n.plugin_id, n.path, '
        '(SELECT COUNT(*) FROM download d WHERE d.novel_id = n.id) AS chapters, '
        '(SELECT COALESCE(SUM(d.size_bytes), 0) FROM download d WHERE d.novel_id = n.id) '
        '+ (SELECT COALESCE(SUM(i.size_bytes), 0) FROM saved_image i WHERE i.key IN (SELECT c.image_key FROM chapter_image c WHERE c.novel_id = n.id)) AS bytes, '
        "(SELECT COUNT(*) FROM download d WHERE d.novel_id = n.id AND d.origin = 'manual') AS manual_chapters, "
        '(SELECT COUNT(*) FROM chapter_state s WHERE s.novel_id = n.id AND s.read = 1) AS read_chapters, '
        '(SELECT COUNT(*) FROM chapter_state s WHERE s.novel_id = n.id AND '
        '  (s.read = 1 OR s.last_read_at IS NOT NULL OR s.pos_offset IS NOT NULL)) AS progress '
        'FROM novel n WHERE n.deleted_at IS NULL) '
        'WHERE chapters > 0 OR progress > 0 ORDER BY bytes DESC, name',
        readsFrom: {download, novel, chapterState, savedImage, chapterImage},
      )
          .map((r) => (
                novelId: r.read<String>('novel_id'),
                name: r.read<String>('name'),
                pluginId: r.read<String>('plugin_id'),
                path: r.read<String>('path'),
                chapters: r.read<int>('chapters'),
                bytes: r.read<int>('bytes'),
                manualChapters: r.read<int>('manual_chapters'),
                readChapters: r.read<int>('read_chapters'),
                hasProgress: r.read<int>('progress') > 0,
              ))
          .get();

  /// Downloads (manual or saved as read) of chapters marked read.
  Future<List<DownloadRow>> downloadsOfReadChapters() => customSelect(
        'SELECT d.* FROM download d JOIN chapter_state s '
        'ON s.novel_id = d.novel_id AND s.chapter_path = d.chapter_path WHERE s.read = 1',
        readsFrom: {download, chapterState},
      ).asyncMap((r) => download.mapFromRow(r)).get();
}
