import 'package:drift/drift.dart';

import '../database.dart';
import '../tables/library.dart';
import '../tables/local.dart';

part 'maintenance_dao.g.dart';

/// Result of [MaintenanceDao.cleanUp].
typedef CleanupResult = ({int novelsDeleted, int chapterListsDropped});

/// Background cleanup (run shortly after app start, see docs/architecture/schema.md).
@DriftAccessor(tables: [Novel, Chapter, ChapterState, Download])
class MaintenanceDao extends DatabaseAccessor<AppDatabase> with _$MaintenanceDaoMixin {
  MaintenanceDao(super.db);

  /// Deletes browse-only novels (never in the library, no reading state, no
  /// downloads) untouched for [staleAfter], and drops the cached chapter lists
  /// of other non-library novels not opened for [staleAfter].
  Future<CleanupResult> cleanUp({Duration staleAfter = const Duration(days: 30)}) => transaction(() async {
        final cutoff = db.nowMs() - staleAfter.inMilliseconds;
        final deleted = await customUpdate(
          'DELETE FROM novel WHERE in_library = 0 AND updated_at < ? '
          'AND NOT EXISTS (SELECT 1 FROM chapter_state s WHERE s.novel_id = novel.id) '
          'AND NOT EXISTS (SELECT 1 FROM download d WHERE d.novel_id = novel.id)',
          variables: [Variable.withInt(cutoff)],
          updates: {novel, chapter},
          updateKind: UpdateKind.delete,
        );
        final dropped = await customUpdate(
          'DELETE FROM chapter WHERE novel_id IN (SELECT n.id FROM novel n WHERE n.in_library = 0 '
          'AND COALESCE((SELECT MAX(s.last_read_at) FROM chapter_state s WHERE s.novel_id = n.id), n.updated_at) < ?) '
          'AND NOT EXISTS (SELECT 1 FROM download d WHERE d.novel_id = chapter.novel_id AND d.chapter_path = chapter.path)',
          variables: [Variable.withInt(cutoff)],
          updates: {chapter},
          updateKind: UpdateKind.delete,
        );
        // Update entries are only useful for a while.
        await customUpdate(
          'DELETE FROM update_log WHERE found_at < ?',
          variables: [Variable.withInt(db.nowMs() - const Duration(days: 60).inMilliseconds)],
          updates: {db.updateLog},
          updateKind: UpdateKind.delete,
        );
        return (novelsDeleted: deleted, chapterListsDropped: dropped);
      });
}
