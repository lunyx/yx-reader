import 'package:drift/drift.dart';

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
@DriftAccessor(tables: [Download, Novel, ChapterState])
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

  Future<void> removeDownloads(String novelId, Iterable<String> chapterPaths) =>
      (delete(download)..where((d) => d.novelId.equals(novelId) & d.chapterPath.isIn(chapterPaths))).go();

  Future<int> totalSize({DownloadOrigin? origin}) async {
    final q = selectOnly(download)..addColumns([download.sizeBytes.sum()]);
    if (origin != null) q.where(download.origin.equalsValue(origin));
    return await q.map((r) => r.read(download.sizeBytes.sum())).getSingle() ?? 0;
  }

  /// Oldest saved-as-read downloads first, for evicting under a storage limit.
  /// Manual downloads are never returned.
  Future<List<DownloadRow>> oldestReadDownloads(int limit) => (select(download)
        ..where((d) => d.origin.equalsValue(DownloadOrigin.read))
        ..orderBy([(d) => OrderingTerm.asc(d.downloadedAt)])
        ..limit(limit))
      .get();

  Future<List<DownloadRow>> allDownloads() => select(download).get();

  /// Novels with stored chapters or reading progress: counts and sizes,
  /// largest first, then by name.
  Future<List<NovelDownloadUsage>> usageByNovel() => customSelect(
        'SELECT * FROM (SELECT n.id AS novel_id, COALESCE(n.custom_name, n.name) AS name, n.plugin_id, n.path, '
        '(SELECT COUNT(*) FROM download d WHERE d.novel_id = n.id) AS chapters, '
        '(SELECT COALESCE(SUM(d.size_bytes), 0) FROM download d WHERE d.novel_id = n.id) AS bytes, '
        "(SELECT COUNT(*) FROM download d WHERE d.novel_id = n.id AND d.origin = 'manual') AS manual_chapters, "
        '(SELECT COUNT(*) FROM chapter_state s WHERE s.novel_id = n.id AND s.read = 1) AS read_chapters, '
        '(SELECT COUNT(*) FROM chapter_state s WHERE s.novel_id = n.id AND '
        '  (s.read = 1 OR s.last_read_at IS NOT NULL OR s.pos_offset IS NOT NULL)) AS progress '
        'FROM novel n WHERE n.deleted_at IS NULL) '
        'WHERE chapters > 0 OR progress > 0 ORDER BY bytes DESC, name',
        readsFrom: {download, novel, chapterState},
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
