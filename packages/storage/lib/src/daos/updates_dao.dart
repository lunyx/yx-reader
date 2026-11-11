import 'package:drift/drift.dart';

import '../converters.dart';
import '../database.dart';
import '../models.dart';
import '../tables/library.dart';
import '../tables/local.dart';

part 'updates_dao.g.dart';

/// Chapters found by library updates (the Updates tab).
@DriftAccessor(tables: [UpdateLog, Novel, Chapter, ChapterState])
class UpdatesDao extends DatabaseAccessor<AppDatabase> with _$UpdatesDaoMixin {
  UpdatesDao(super.db);

  /// Records chapters found for [novelId] (already recorded ones are kept).
  /// Returns how many were new.
  Future<int> record(String novelId, Iterable<String> chapterPaths) async {
    final now = db.now();
    var added = 0;
    await transaction(() async {
      for (final path in chapterPaths) {
        // customUpdate reports rows changed (0 when the entry already existed).
        added += await customUpdate(
          'INSERT OR IGNORE INTO update_log (novel_id, chapter_path, found_at) VALUES (?, ?, ?)',
          variables: [Variable.withString(novelId), Variable.withString(path), Variable.withInt(const EpochMs().toSql(now))],
          updates: {updateLog},
          updateKind: UpdateKind.insert,
        );
      }
    });
    return added;
  }

  /// Newest first, then novel, then chapters in reading order. Chapters the
  /// source no longer lists and deleted novels are left out.
  Stream<List<UpdateEntry>> watchUpdates({int limit = 1000}) => customSelect(
        'SELECT n.*, u.chapter_path AS u_chapter_path, u.found_at AS u_found_at, c.name AS u_chapter_name, c.section AS u_section, '
        '(SELECT COUNT(DISTINCT section) FROM chapter WHERE novel_id = u.novel_id) AS u_section_count, '
        'COALESCE(s.read, 0) AS u_read '
        'FROM update_log u '
        'JOIN novel n ON n.id = u.novel_id AND n.deleted_at IS NULL '
        'JOIN chapter c ON c.novel_id = u.novel_id AND c.path = u.chapter_path '
        'LEFT JOIN chapter_state s ON s.novel_id = u.novel_id AND s.chapter_path = u.chapter_path '
        'ORDER BY u.found_at DESC, n.id, c.position LIMIT ?',
        variables: [Variable.withInt(limit)],
        readsFrom: {updateLog, novel, chapter, chapterState},
      ).watch().map((rows) => [
            for (final r in rows)
              UpdateEntry(
                novel: novel.map(r.data),
                chapterPath: r.read<String>('u_chapter_path'),
                chapterName: r.read<String>('u_chapter_name'),
                section: r.read<String>('u_section'),
                sectionCount: r.read<int>('u_section_count'),
                foundAt: const EpochMs().fromSql(r.read<int>('u_found_at')),
                read: r.read<int>('u_read') == 1,
              ),
          ]);

  Future<void> clear() => delete(updateLog).go();

  /// Deletes entries found before [cutoff]; returns how many.
  Future<int> deleteOlderThan(DateTime cutoff) =>
      (delete(updateLog)..where((u) => u.foundAt.isSmallerThanValue(const EpochMs().toSql(cutoff)))).go();
}
