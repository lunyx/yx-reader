import 'dart:async';
import 'dart:io';

import 'package:storage/storage.dart';

import '../novel/novel_service.dart';
import 'app_log.dart';
import 'cover_cache.dart';

/// Space used on disk, by kind.
class StorageUsage {
  const StorageUsage({
    required this.downloadedBytes,
    required this.downloadedChapters,
    required this.savedBytes,
    required this.savedChapters,
    required this.coverBytes,
    required this.databaseBytes,
  });

  /// Chapters downloaded on purpose (never removed automatically).
  final int downloadedBytes, downloadedChapters;

  /// Chapters saved as you read (evicted oldest first under a limit).
  final int savedBytes, savedChapters;
  final int coverBytes;
  final int databaseBytes;

  int get totalBytes => downloadedBytes + savedBytes + coverBytes + databaseBytes;
}

/// Settings key: limit for chapters saved as you read, in MB (null: none).
const savedChaptersLimitKey = 'savedChaptersLimitMb';

/// Measures and frees app storage: downloaded and saved chapters, covers.
class StorageManager {
  StorageManager({required this.db, required this.novels, required this.covers, required this.databaseFile, required this.log});

  final AppDatabase db;
  final NovelService novels;
  final CoverCache covers;

  /// The SQLite file (null for an in-memory database).
  final File? databaseFile;
  final AppLog log;

  Directory get _downloads => novels.downloadsDir;

  Future<StorageUsage> usage() async {
    final rows = await db.downloadsDao.allDownloads();
    var downloaded = 0, downloadedCount = 0, saved = 0, savedCount = 0;
    for (final r in rows) {
      if (r.origin == DownloadOrigin.manual) {
        downloaded += r.sizeBytes;
        downloadedCount++;
      } else {
        saved += r.sizeBytes;
        savedCount++;
      }
    }
    var database = 0;
    if (databaseFile case final f?) {
      for (final suffix in ['', '-wal', '-shm']) {
        final part = File('${f.path}$suffix');
        if (await part.exists()) database += await part.length();
      }
    }
    return StorageUsage(
      downloadedBytes: downloaded,
      downloadedChapters: downloadedCount,
      savedBytes: saved,
      savedChapters: savedCount,
      coverBytes: await covers.sizeBytes(),
      databaseBytes: database,
    );
  }

  Future<int?> savedLimitMb() async {
    final v = await db.settingsDao.getSetting(savedChaptersLimitKey);
    return v is int && v > 0 ? v : null;
  }

  /// Sets the limit and applies it; returns how many saved chapters were removed.
  Future<int> setSavedLimitMb(int? mb) async {
    await db.settingsDao.setSetting(savedChaptersLimitKey, mb);
    return enforceSavedLimit();
  }

  DateTime _lastEnforced = DateTime(0);

  /// After a chapter is saved as read: enforce the limit, at most once a minute.
  void noteSaved() {
    if (DateTime.now().difference(_lastEnforced) < const Duration(minutes: 1)) return;
    _lastEnforced = DateTime.now();
    unawaited(enforceSavedLimit().catchError((Object e) {
      log.warn(LogSource.app, 'Enforcing the saved-chapters limit failed', details: e);
      return 0;
    }));
  }

  /// Deletes the oldest chapters saved as read until they fit the limit.
  /// Manual downloads are never touched. Returns how many were deleted.
  /// [limitBytes] overrides the setting (tests).
  Future<int> enforceSavedLimit({int? limitBytes}) async {
    final limitMb = await savedLimitMb();
    final limit = limitBytes ?? (limitMb == null ? null : limitMb * 1024 * 1024);
    if (limit == null) return 0;
    var total = await db.downloadsDao.totalSize(origin: DownloadOrigin.read);
    var deleted = 0;
    while (total > limit) {
      final batch = await db.downloadsDao.oldestReadDownloads(50);
      if (batch.isEmpty) break;
      final chosen = <DownloadRow>[];
      for (final r in batch) {
        if (total <= limit) break;
        chosen.add(r);
        total -= r.sizeBytes;
      }
      deleted += await _delete(chosen);
    }
    if (deleted > 0) log.info(LogSource.app, 'Removed $deleted oldest saved chapters to stay under ${(limit / 1048576).toStringAsFixed(1)} MB');
    return deleted;
  }

  /// Deletes every chapter saved as you read (downloads are kept).
  Future<int> deleteSavedChapters() async =>
      _delete([for (final r in await db.downloadsDao.allDownloads()) if (r.origin == DownloadOrigin.read) r]);

  /// Deletes downloaded and saved copies of chapters marked read.
  Future<int> deleteReadChapters() async => _delete(await db.downloadsDao.downloadsOfReadChapters());

  Future<int> _delete(List<DownloadRow> rows) async {
    final byNovel = <String, List<String>>{};
    for (final r in rows) {
      byNovel.putIfAbsent(r.novelId, () => []).add(r.chapterPath);
    }
    var n = 0;
    for (final MapEntry(key: novel, value: paths) in byNovel.entries) {
      n += await novels.deleteDownloads(novel, paths);
    }
    return n;
  }

  /// Removes chapter files with no index entry (older than [minAge], so a
  /// save in progress is left alone) and index entries whose file is gone.
  Future<({int files, int entries})> cleanOrphans({Duration minAge = const Duration(minutes: 10)}) async {
    final rows = await db.downloadsDao.allDownloads();
    final known = {for (final r in rows) r.filePath};
    var files = 0;
    if (await _downloads.exists()) {
      final root = _downloads.path;
      final cutoff = DateTime.now().subtract(minAge);
      await for (final e in _downloads.list(recursive: true)) {
        if (e is! File) continue;
        final relative = e.path.substring(root.length + 1).replaceAll(r'\', '/');
        if (known.contains(relative)) continue;
        try {
          if ((await e.lastModified()).isAfter(cutoff)) continue;
          await e.delete();
          files++;
        } on FileSystemException {
          // In use or already gone.
        }
      }
    }
    final missing = <String, List<String>>{};
    for (final r in rows) {
      if (!await File('${_downloads.path}/${r.filePath}').exists()) missing.putIfAbsent(r.novelId, () => []).add(r.chapterPath);
    }
    var entries = 0;
    for (final MapEntry(key: novel, value: paths) in missing.entries) {
      await db.downloadsDao.removeDownloads(novel, paths);
      entries += paths.length;
    }
    if (files + entries > 0) log.info(LogSource.app, 'Storage cleanup: $files stray chapter files, $entries missing entries');
    return (files: files, entries: entries);
  }
}
