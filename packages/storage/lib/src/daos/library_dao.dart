import 'package:drift/drift.dart';

import '../database.dart';
import '../models.dart';
import '../tables/library.dart';
import '../tables/local.dart';

part 'library_dao.g.dart';

/// Novels, their cached chapter lists, and per-chapter reading state.
@DriftAccessor(tables: [Novel, Chapter, ChapterState, Download, ChapterListFetch])
class LibraryDao extends DatabaseAccessor<AppDatabase> with _$LibraryDaoMixin {
  LibraryDao(super.db);

  // --- novels ---

  Future<NovelRow?> novelById(String id) =>
      (select(novel)..where((n) => n.id.equals(id) & n.deletedAt.isNull())).getSingleOrNull();

  Future<NovelRow?> novelBySource(String pluginId, String path) => (select(novel)
        ..where((n) => n.pluginId.equals(pluginId) & n.path.equals(path) & n.deletedAt.isNull()))
      .getSingleOrNull();

  /// The library novels that belong to a source, by title.
  Future<List<NovelRow>> libraryNovelsOf(String pluginId) => (select(novel)
        ..where((n) => n.pluginId.equals(pluginId) & n.inLibrary.equals(true) & n.deletedAt.isNull())
        ..orderBy([(n) => OrderingTerm(expression: coalesce([n.customName, n.name]), mode: OrderingMode.asc)]))
      .get();

  Stream<NovelRow?> watchNovel(String id) =>
      (select(novel)..where((n) => n.id.equals(id) & n.deletedAt.isNull())).watchSingleOrNull();

  /// Inserts or refreshes a novel's source metadata; returns its id.
  /// User fields (library membership, overrides) are left untouched.
  Future<String> upsertNovel(NovelInput input) => transaction(() async {
        final now = db.now();
        final existing = await novelBySource(input.pluginId, input.path);
        final metadata = NovelCompanion(
          name: Value(input.name),
          cover: Value(input.cover),
          summary: Value(input.summary),
          author: Value(input.author),
          artist: Value(input.artist),
          status: Value(input.status),
          genres: Value(input.genres),
          totalPages: Value(input.totalPages),
          fetchedAt: Value(now),
          updatedAt: Value(now),
        );
        if (existing != null) {
          await (update(novel)..where((n) => n.id.equals(existing.id))).write(metadata);
          return existing.id;
        }
        final id = db.newId();
        await into(novel).insert(metadata.copyWith(
          id: Value(id),
          pluginId: Value(input.pluginId),
          path: Value(input.path),
          createdAt: Value(now),
        ));
        return id;
      });

  /// The title shown instead of the source's; null or blank goes back to the source's.
  Future<void> setCustomName(String novelId, String? name) =>
      (update(novel)..where((n) => n.id.equals(novelId))).write(NovelCompanion(
        customName: Value(_blankToNull(name)),
        updatedAt: Value(db.now()),
      ));

  /// The cover shown instead of the source's (an image address); null or blank goes back to the source's.
  Future<void> setCustomCover(String novelId, String? url) =>
      (update(novel)..where((n) => n.id.equals(novelId))).write(NovelCompanion(
        customCover: Value(_blankToNull(url)),
        updatedAt: Value(db.now()),
      ));

  Future<void> setInLibrary(String novelId, bool inLibrary) async {
    final now = db.now();
    await (update(novel)..where((n) => n.id.equals(novelId))).write(NovelCompanion(
      inLibrary: Value(inLibrary),
      addedAt: inLibrary ? Value(now) : const Value.absent(),
      updatedAt: Value(now),
    ));
  }

  /// Library novels with unread / downloaded / total chapter counts.
  /// [categoryId]: null for all; [uncategorized] for novels in no category.
  Stream<List<LibraryNovel>> watchLibrary({String? categoryId, bool uncategorized = false}) {
    final where = StringBuffer('n.in_library = 1 AND n.deleted_at IS NULL');
    final vars = <Variable<Object>>[];
    if (categoryId != null) {
      where.write(' AND EXISTS (SELECT 1 FROM novel_category nc WHERE nc.novel_id = n.id '
          'AND nc.category_id = ? AND nc.deleted_at IS NULL)');
      vars.add(Variable.withString(categoryId));
    } else if (uncategorized) {
      where.write(' AND NOT EXISTS (SELECT 1 FROM novel_category nc JOIN category c ON c.id = nc.category_id '
          'WHERE nc.novel_id = n.id AND nc.deleted_at IS NULL AND c.deleted_at IS NULL)');
    }
    return customSelect(
      'SELECT n.*, '
      '(SELECT COUNT(*) FROM chapter c WHERE c.novel_id = n.id) AS total, '
      '(SELECT COUNT(*) FROM chapter c LEFT JOIN chapter_state s '
      '   ON s.novel_id = c.novel_id AND s.chapter_path = c.path '
      '   WHERE c.novel_id = n.id AND COALESCE(s.read, 0) = 0) AS unread, '
      '(SELECT COUNT(*) FROM download d WHERE d.novel_id = n.id) AS downloaded, '
      '(SELECT COUNT(*) FROM chapter_state s WHERE s.novel_id = n.id AND s.orphaned = 0 '
      '   AND (s.read = 1 OR s.last_read_at IS NOT NULL)) AS started, '
      '(SELECT MAX(s.last_read_at) FROM chapter_state s WHERE s.novel_id = n.id) AS last_read, '
      '(SELECT MAX(u.found_at) FROM update_log u WHERE u.novel_id = n.id) AS last_found, '
      '(SELECT group_concat(nc.category_id) FROM novel_category nc JOIN category c ON c.id = nc.category_id '
      '   WHERE nc.novel_id = n.id AND nc.deleted_at IS NULL AND c.deleted_at IS NULL) AS category_ids, '
      '(SELECT COUNT(*) FROM novel_category nc JOIN category c ON c.id = nc.category_id '
      '   WHERE nc.novel_id = n.id AND nc.deleted_at IS NULL AND c.deleted_at IS NULL AND c.exclude_from_updates = 1) AS excluded_categories '
      'FROM novel n WHERE $where ORDER BY COALESCE(n.custom_name, n.name) COLLATE NOCASE',
      variables: vars,
      readsFrom: {novel, chapter, chapterState, download, db.novelCategory, db.category, db.updateLog},
    ).watch().map((rows) => [
          for (final r in rows)
            LibraryNovel(novel.map(r.data),
                unread: r.read<int>('unread'),
                downloaded: r.read<int>('downloaded'),
                total: r.read<int>('total'),
                started: r.read<int>('started') > 0,
                lastReadAt: _ms(r.readNullable<int>('last_read')),
                lastFoundAt: _ms(r.readNullable<int>('last_found')),
                categoryIds: {...?r.readNullable<String>('category_ids')?.split(',')},
                inExcludedCategory: r.read<int>('excluded_categories') > 0),
        ]);
  }

  // --- chapter list (source cache) ---

  /// Replaces a novel's cached chapter list in one transaction. Reading state
  /// is keyed by path and isn't touched. [fetched]: the list just came from
  /// the source (false when only re-sorting the stored one), which updates
  /// [chapterListFetchedAt].
  Future<void> replaceChapters(String novelId, List<ChapterInput> chapters, {bool fetched = true}) => transaction(() async {
        await (delete(chapter)..where((c) => c.novelId.equals(novelId))).go();
        await batch((b) => b.insertAll(chapter, [
              for (final c in chapters)
                ChapterCompanion.insert(
                  novelId: novelId,
                  path: c.path,
                  name: c.name,
                  position: c.position,
                  number: Value(c.number),
                  section: Value(c.section),
                  releaseTime: Value(c.releaseTime),
                  scanlator: Value(c.scanlator),
                ),
            ], mode: InsertMode.insertOrReplace));
        if (fetched) {
          await into(chapterListFetch).insertOnConflictUpdate(ChapterListFetchCompanion.insert(novelId: novelId, fetchedAt: db.now()));
        }
      });

  /// When the novel's chapter list was last fetched from its source; null if never
  /// (or before this was recorded).
  Future<DateTime?> chapterListFetchedAt(String novelId) async =>
      (await (select(chapterListFetch)..where((f) => f.novelId.equals(novelId))).getSingleOrNull())?.fetchedAt;

  /// Forgets reading progress for a novel: read marks, positions, last-read
  /// times (its History entry) and time spent. Bookmarks are kept.
  Future<void> resetProgress(String novelId) => (update(chapterState)..where((s) => s.novelId.equals(novelId))).write(
        ChapterStateCompanion(
          read: const Value(false),
          posOffset: const Value(null),
          posLength: const Value(null),
          posPrefix: const Value(null),
          posSuffix: const Value(null),
          posVersion: const Value(null),
          lastReadAt: const Value(null),
          timeSpentMs: const Value(0),
          updatedAt: Value(db.now()),
        ),
      );

  /// One cached chapter, or null if it's not in the stored list.
  Future<ChapterRow?> chapterOf(String novelId, String path) =>
      (select(chapter)..where((c) => c.novelId.equals(novelId) & c.path.equals(path))).getSingleOrNull();

  /// Chapters in source order, with reading state and download status.
  Stream<List<ChapterWithState>> watchChapters(String novelId) {
    final query = select(chapter).join([
      leftOuterJoin(chapterState,
          chapterState.novelId.equalsExp(chapter.novelId) & chapterState.chapterPath.equalsExp(chapter.path)),
      leftOuterJoin(download, download.novelId.equalsExp(chapter.novelId) & download.chapterPath.equalsExp(chapter.path)),
    ])
      ..where(chapter.novelId.equals(novelId))
      ..orderBy([OrderingTerm.asc(chapter.position)]);
    return query.watch().map((rows) => [
          for (final r in rows)
            ChapterWithState(r.readTable(chapter), r.readTableOrNull(chapterState),
                downloaded: r.readTableOrNull(download) != null),
        ]);
  }

  // --- reading state ---

  Future<void> _upsertStates(String novelId, Iterable<String> paths, ChapterStateCompanion change) async {
    final now = db.now();
    final changed = change.copyWith(updatedAt: Value(now));
    await batch((b) {
      for (final path in paths) {
        b.insert(
          chapterState,
          changed.copyWith(novelId: Value(novelId), chapterPath: Value(path)),
          onConflict: DoUpdate((_) => changed, target: [chapterState.novelId, chapterState.chapterPath]),
        );
      }
    });
  }

  /// Marks chapters read or unread. Unread also forgets where the user stopped
  /// in them (the saved spot and its latest-read stamp): otherwise a chapter
  /// opened and then unmarked stays the furthest opened, and Continue keeps
  /// going there.
  Future<void> setRead(String novelId, Iterable<String> paths, {required bool read}) => _upsertStates(
        novelId,
        paths,
        read
            ? const ChapterStateCompanion(read: Value(true))
            : const ChapterStateCompanion(
                read: Value(false),
                posOffset: Value(null),
                posLength: Value(null),
                posPrefix: Value(null),
                posSuffix: Value(null),
                posVersion: Value(null),
                lastReadAt: Value(null),
              ),
      );

  Future<void> setBookmark(String novelId, String path, {required bool bookmarked}) =>
      _upsertStates(novelId, [path], ChapterStateCompanion(bookmark: Value(bookmarked)));

  /// Marks every chapter before [path] (in list order, across sections) as read.
  Future<void> markPreviousRead(String novelId, String path) => transaction(() async {
        final target = await (select(chapter)..where((c) => c.novelId.equals(novelId) & c.path.equals(path)))
            .getSingleOrNull();
        if (target == null) return;
        final before = await (selectOnly(chapter)
              ..addColumns([chapter.path])
              ..where(chapter.novelId.equals(novelId) & chapter.position.isSmallerThanValue(target.position)))
            .map((r) => r.read(chapter.path)!)
            .get();
        await setRead(novelId, before, read: true);
      });

  /// Moves what is kept per chapter (reading state, bookmarks, saved copies and
  /// their images, Updates entries) from old chapter paths to new ones, for
  /// chapters that are the same but were renamed by their source. A target
  /// that already has its own entry is left alone and the old one stays.
  /// Returns how many chapters had reading state moved.
  Future<int> remapChapterPaths(String novelId, Map<String, String> oldToNew) => transaction(() async {
        var moved = 0;
        for (final MapEntry(key: from, value: to) in oldToNew.entries) {
          if (from == to) continue;
          final args = [Variable.withString(to), Variable.withString(novelId), Variable.withString(from)];
          moved += await customUpdate(
            'UPDATE OR IGNORE chapter_state SET chapter_path = ?, updated_at = ${db.nowMs()} WHERE novel_id = ? AND chapter_path = ?',
            variables: args,
            updates: {chapterState},
          );
          for (final table in const ['download', 'chapter_image', 'update_log']) {
            await customUpdate('UPDATE OR IGNORE $table SET chapter_path = ? WHERE novel_id = ? AND chapter_path = ?',
                variables: args, updates: {db.download, db.chapterImage, db.updateLog});
          }
        }
        return moved;
      });

  /// Saves where the user is in a chapter and stamps it as the latest read.
  /// [read] marks it read (sticky: never unmarks). With [forwardOnly] the saved
  /// spot only moves on: going back up the chapter, or leaving from its top,
  /// doesn't take it back (it is where Continue returns to, the furthest point
  /// read). If the chapter's text has changed length since, the new spot is saved.
  Future<void> savePosition(String novelId, String path, TextAnchor anchor, {bool read = false, bool forwardOnly = false}) async {
    var keep = false;
    if (forwardOnly) {
      final saved = await stateOf(novelId, path);
      keep = saved?.posOffset != null && saved!.posLength == anchor.length && anchor.offset <= saved.posOffset!;
    }
    await _upsertStates(
      novelId,
      [path],
      ChapterStateCompanion(
        posOffset: keep ? const Value.absent() : Value(anchor.offset),
        posLength: keep ? const Value.absent() : Value(anchor.length),
        posPrefix: keep ? const Value.absent() : Value(anchor.prefix),
        posSuffix: keep ? const Value.absent() : Value(anchor.suffix),
        posVersion: keep ? const Value.absent() : Value(anchor.version),
        lastReadAt: Value(db.now()),
        read: read ? const Value(true) : const Value.absent(),
      ),
    );
  }

  Future<void> addTimeSpent(String novelId, String path, Duration spent) async {
    final now = db.nowMs();
    await customStatement(
      'INSERT INTO chapter_state (novel_id, chapter_path, time_spent_ms, updated_at) VALUES (?, ?, ?, ?) '
      'ON CONFLICT (novel_id, chapter_path) DO UPDATE SET '
      'time_spent_ms = time_spent_ms + excluded.time_spent_ms, updated_at = excluded.updated_at',
      [novelId, path, spent.inMilliseconds, now],
    );
  }

  Future<ChapterStateRow?> stateOf(String novelId, String path) => (select(chapterState)
        ..where((s) => s.novelId.equals(novelId) & s.chapterPath.equals(path)))
      .getSingleOrNull();

  /// "Continue reading": the furthest chapter (in source order) the user has
  /// opened, with its saved position (user decision, Nov 9 2026). Re-reading
  /// an earlier chapter doesn't move it back. Chapters missing from the cached
  /// list fall back to the most recently read one.
  Future<ChapterStateRow?> continueReading(String novelId) async {
    final rows = await customSelect(
      'SELECT s.* FROM chapter_state s '
      'JOIN chapter c ON c.novel_id = s.novel_id AND c.path = s.chapter_path '
      'WHERE s.novel_id = ? AND s.last_read_at IS NOT NULL AND s.orphaned = 0 '
      'ORDER BY c.position DESC LIMIT 1',
      variables: [Variable.withString(novelId)],
      readsFrom: {chapterState, chapter},
    ).get();
    if (rows.isNotEmpty) return chapterState.map(rows.single.data);
    return (select(chapterState)
          ..where((s) => s.novelId.equals(novelId) & s.lastReadAt.isNotNull() & s.orphaned.equals(false))
          ..orderBy([(s) => OrderingTerm.desc(s.lastReadAt)])
          ..limit(1))
        .getSingleOrNull();
  }

  /// Where "Continue" goes: the furthest chapter opened (resuming at its
  /// position), unless chapters further on are marked read (e.g. read on the
  /// site), then the chapter after the furthest read one. Null if nothing has
  /// been opened or marked read ("Start reading").
  Future<String?> continueChapter(String novelId) async {
    final opened = await continueReading(novelId);
    final furthestRead = await customSelect(
      'SELECT c.path, c.position FROM chapter_state s '
      'JOIN chapter c ON c.novel_id = s.novel_id AND c.path = s.chapter_path '
      'WHERE s.novel_id = ? AND s.read = 1 AND s.orphaned = 0 '
      'ORDER BY c.position DESC LIMIT 1',
      variables: [Variable.withString(novelId)],
      readsFrom: {chapterState, chapter},
    ).getSingleOrNull();
    if (furthestRead == null) return opened?.chapterPath;
    final readPos = furthestRead.read<int>('position');
    if (opened != null) {
      final at = await customSelect(
        'SELECT position FROM chapter WHERE novel_id = ? AND path = ?',
        variables: [Variable.withString(novelId), Variable.withString(opened.chapterPath)],
        readsFrom: {chapter},
      ).getSingleOrNull();
      // Not in the cached list: can't compare, keep the reading position.
      if (at == null) return opened.chapterPath;
      if (at.read<int>('position') >= readPos) return opened.chapterPath;
    }
    final next = await customSelect(
      'SELECT path FROM chapter WHERE novel_id = ? '
      'AND position > ? ORDER BY position LIMIT 1',
      variables: [Variable.withString(novelId), Variable.withInt(readPos)],
      readsFrom: {chapter},
    ).getSingleOrNull();
    return next?.read<String>('path') ?? furthestRead.read<String>('path');
  }

  /// Latest chapter read per novel, most recent first.
  Stream<List<HistoryEntry>> watchHistory({int limit = 200}) => customSelect(
        'SELECT s.*, c.name AS chapter_name, c.section AS chapter_section, '
        '(SELECT COUNT(DISTINCT section) FROM chapter WHERE novel_id = s.novel_id) AS section_count FROM chapter_state s '
        'JOIN novel n ON n.id = s.novel_id AND n.deleted_at IS NULL '
        'LEFT JOIN chapter c ON c.novel_id = s.novel_id AND c.path = s.chapter_path '
        'WHERE s.last_read_at IS NOT NULL AND s.orphaned = 0 AND s.last_read_at = '
        '  (SELECT MAX(s2.last_read_at) FROM chapter_state s2 WHERE s2.novel_id = s.novel_id AND s2.orphaned = 0) '
        'ORDER BY s.last_read_at DESC LIMIT ?',
        variables: [Variable.withInt(limit)],
        readsFrom: {chapterState, novel, chapter},
      ).watch().asyncMap((rows) async {
        final ids = {for (final r in rows) r.read<String>('novel_id')};
        final novels = {
          for (final n in await (select(novel)..where((n) => n.id.isIn(ids))).get()) n.id: n,
        };
        return [
          for (final r in rows)
            HistoryEntry(novels[r.read<String>('novel_id')]!, chapterState.map(r.data), r.readNullable<String>('chapter_name'),
                section: r.readNullable<String>('chapter_section'), sectionCount: r.read<int>('section_count')),
        ];
      });

  /// Removes a novel (or all novels) from history without touching read flags.
  Future<void> clearHistory({String? novelId}) async {
    final now = db.now();
    final q = update(chapterState)..where((s) => s.lastReadAt.isNotNull());
    if (novelId != null) q.where((s) => s.novelId.equals(novelId));
    await q.write(ChapterStateCompanion(lastReadAt: const Value(null), updatedAt: Value(now)));
  }
}

DateTime? _ms(int? v) => v == null ? null : DateTime.fromMillisecondsSinceEpoch(v);

String? _blankToNull(String? s) {
  final t = s?.trim();
  return t == null || t.isEmpty ? null : t;
}
