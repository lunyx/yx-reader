import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:storage/storage.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  test('file database opens on a background isolate in WAL mode and persists', () async {
    final dir = await Directory.systemTemp.createTemp('yx_storage_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/app.db');

    var db = AppDatabase.open(file);
    final id = await db.libraryDao.upsertNovel(novelInput('/n'));
    final mode = await db.customSelect('PRAGMA journal_mode').getSingle();
    expect(mode.data.values.single, 'wal');
    await db.close();

    db = AppDatabase.open(file);
    expect((await db.libraryDao.novelById(id))!.path, '/n');
    await db.close();
  });

  test('migration 1 -> 7 (through every step) adds the update log, fetch times, the category flag, renames the section column adds the image tables and the Local volumes table, keeping existing data', () async {
    final dir = await Directory.systemTemp.createTemp('yx_migration_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/app.db');

    // A version-1 database: today's schema without the v2 and v3 tables, user_version 1.
    var db = AppDatabase.open(file);
    final id = await db.libraryDao.upsertNovel(novelInput('/n'));
    await db.libraryDao.replaceChapters(id, chapters(3));
    await db.libraryDao.setRead(id, ['/c/0'], read: true);
    await db.customStatement('DROP INDEX update_log_found');
    await db.customStatement('DROP TABLE update_log');
    await db.customStatement('DROP TABLE chapter_list_fetch');
    await db.customStatement('ALTER TABLE category DROP COLUMN exclude_from_updates');
    await asVersion4Chapters(db);
    await db.customStatement('PRAGMA user_version = 1');
    await db.close();

    db = AppDatabase.open(file); // upgrades
    expect((await db.customSelect('PRAGMA user_version').getSingle()).data.values.single, 8);
    expect(await db.libraryDao.novelById(id), isNotNull, reason: 'existing data kept');
    expect((await db.libraryDao.watchChapters(id).first).where((c) => c.read), hasLength(1));
    expect(await db.updatesDao.record(id, ['/c/2']), 1, reason: 'the new table works');
    expect((await db.updatesDao.watchUpdates().first).map((e) => e.chapterPath), ['/c/2']);
    final index = await db.customSelect("SELECT name FROM sqlite_master WHERE type = 'index' AND name = 'update_log_found'").get();
    expect(index, hasLength(1), reason: 'and its index');
    expect(await db.libraryDao.chapterListFetchedAt(id), isNull, reason: 'no fetch time recorded for lists fetched before v3');
    await db.libraryDao.replaceChapters(id, chapters(3));
    expect(await db.libraryDao.chapterListFetchedAt(id), isNotNull, reason: 'the v3 table works');
    await db.close();

    db = AppDatabase.open(file); // already current: nothing to do
    expect((await db.updatesDao.watchUpdates().first), hasLength(1));
    await db.close();
  });

  test('migration 2 -> 3 adds the fetch-time table and keeps existing data', () async {
    final dir = await Directory.systemTemp.createTemp('yx_migration3_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/app.db');

    var db = AppDatabase.open(file);
    final id = await db.libraryDao.upsertNovel(novelInput('/n'));
    await db.libraryDao.replaceChapters(id, chapters(2));
    await db.updatesDao.record(id, ['/c/1']);
    await db.customStatement('DROP TABLE chapter_list_fetch');
    await db.customStatement('ALTER TABLE category DROP COLUMN exclude_from_updates');
    await asVersion4Chapters(db);
    await db.customStatement('PRAGMA user_version = 2');
    await db.close();

    db = AppDatabase.open(file);
    expect((await db.customSelect('PRAGMA user_version').getSingle()).data.values.single, 8);
    expect((await db.updatesDao.watchUpdates().first).map((e) => e.chapterPath), ['/c/1'], reason: 'v2 data kept');
    expect(await db.libraryDao.chapterListFetchedAt(id), isNull);
    await db.libraryDao.replaceChapters(id, chapters(2));
    expect(await db.libraryDao.chapterListFetchedAt(id), isNotNull);
    await db.close();
  });

  test('migration 3 -> 4 adds the category flag: existing categories are not excluded, and the flag works', () async {
    final dir = await Directory.systemTemp.createTemp('yx_migration4_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/app.db');

    var db = AppDatabase.open(file);
    final novelId = await db.libraryDao.upsertNovel(novelInput('/n'));
    final cat = await db.categoriesDao.createCategory('Reading');
    await db.categoriesDao.setNovelCategories(novelId, {cat});
    await db.customStatement('ALTER TABLE category DROP COLUMN exclude_from_updates');
    await asVersion4Chapters(db);
    await db.customStatement('PRAGMA user_version = 3');
    await db.close();

    db = AppDatabase.open(file);
    expect((await db.customSelect('PRAGMA user_version').getSingle()).data.values.single, 8);
    final categories = await db.categoriesDao.watchCategories().first;
    expect(categories.map((c) => (c.name, c.excludeFromUpdates)), [('Reading', false)], reason: 'kept, not excluded');
    expect(await db.categoriesDao.categoriesOf(novelId), {cat}, reason: 'membership kept');
    await db.categoriesDao.setExcludeFromUpdates(cat, true);
    expect(await db.categoriesDao.isNovelExcluded(novelId), isTrue);
    await db.close();
  });

  test('migration 4 -> 5 renames chapter.page to section, orders by position alone, and keeps chapters and reading state', () async {
    final dir = await Directory.systemTemp.createTemp('yx_migration5_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/app.db');

    var db = AppDatabase.open(file);
    final id = await db.libraryDao.upsertNovel(novelInput('/n'));
    await db.libraryDao.replaceChapters(id, [
      const ChapterInput(path: '/a', name: 'A', position: 0, section: 'Volume 1'),
      const ChapterInput(path: '/b', name: 'B', position: 1, section: 'Volume 1'),
      const ChapterInput(path: '/c', name: 'C', position: 2, section: 'Side Stories'),
    ]);
    await db.libraryDao.setRead(id, ['/a'], read: true);
    await asVersion4Chapters(db); // the old column name and index
    await db.customStatement('PRAGMA user_version = 4');
    await db.close();

    db = AppDatabase.open(file); // upgrades
    expect((await db.customSelect('PRAGMA user_version').getSingle()).data.values.single, 8);
    final list = await db.libraryDao.watchChapters(id).first;
    expect(list.map((c) => (c.chapter.path, c.chapter.section, c.read)),
        [('/a', 'Volume 1', true), ('/b', 'Volume 1', false), ('/c', 'Side Stories', false)]);
    final columns = (await db.customSelect('PRAGMA table_info(chapter)').get()).map((r) => r.read<String>('name'));
    expect(columns, contains('section'));
    expect(columns, isNot(contains('page')));
    final index = await db.customSelect("SELECT sql FROM sqlite_master WHERE type = 'index' AND name = 'chapter_order'").getSingle();
    expect(index.read<String>('sql'), allOf(contains('novel_id'), contains('position'), isNot(contains('section'))));
    await db.libraryDao.replaceChapters(id, [const ChapterInput(path: '/z', name: 'Z', position: 0)]);
    expect((await db.libraryDao.watchChapters(id).first).single.chapter.section, '1', reason: 'the default carried over');
    await db.close();
  });

  test('migration 5 -> 6 adds the image tables: images can be saved, linked, and dropped with their chapter', () async {
    final dir = await Directory.systemTemp.createTemp('yx_migration6_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/app.db');

    var db = AppDatabase.open(file);
    final id = await db.libraryDao.upsertNovel(novelInput('/n'));
    await db.libraryDao.replaceChapters(id, chapters(2));
    await asVersion5(db);
    await db.customStatement('PRAGMA user_version = 5');
    await db.close();

    db = AppDatabase.open(file); // upgrades (through 6 to the current version)
    expect((await db.customSelect('PRAGMA user_version').getSingle()).data.values.single, 8);
    final d = db.downloadsDao;
    await d.recordImage('k1', 100);
    await d.recordImage('k2', 50);
    await d.linkImages(id, '/c/0', ['k1', 'k2']);
    await d.linkImages(id, '/c/1', ['k1']);
    expect(await d.imageBytes(), 150);
    expect(await d.unlinkedImages(), isEmpty);
    await d.recordDownload(novelId: id, chapterPath: '/c/0', filePath: 'f', sizeBytes: 1, origin: DownloadOrigin.manual);
    await d.removeDownloads(id, ['/c/0']); // the chapter's links go; k2 was only used there
    expect((await d.unlinkedImages()).map((r) => r.key), ['k2']);
    await d.removeImages(['k2']);
    expect(await d.imageBytes(), 100);
    await db.close();
  });

  test('migration 6 -> 7 adds the Local volumes table: fingerprints and parsed books are kept, and marked missing without being lost', () async {
    final dir = await Directory.systemTemp.createTemp('yx_migration7_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/app.db');

    var db = AppDatabase.open(file);
    await asVersion6(db);
    await db.customStatement('PRAGMA user_version = 6');
    await db.close();

    db = AppDatabase.open(file); // upgrades
    expect((await db.customSelect('PRAGMA user_version').getSingle()).data.values.single, 8);
    final d = db.sourcesDao;
    await d.saveLocalVolume(const LocalVolumeRow(folderId: 'local', novelFolder: 'Overlord', fileName: 'Vol 1.epub', size: 1000, modifiedMs: 5, sha256: 'abc', book: '{}', missing: false));
    await d.saveLocalVolume(const LocalVolumeRow(folderId: 'local', novelFolder: 'Overlord', fileName: 'Vol 2.epub', size: -1, modifiedMs: null, sha256: 'def', book: '{}', missing: false));
    await d.saveLocalVolume(const LocalVolumeRow(folderId: 'local', novelFolder: 'Other', fileName: 'x.epub', size: 1, modifiedMs: 1, sha256: 'x', book: '{}', missing: false));
    expect(await d.localVolumeCount(), 3);
    await d.setLocalVolumesMissing('local', 'Overlord', ['Vol 2.epub'], missing: true);
    final rows = {for (final r in await d.localVolumes('local', 'Overlord')) r.fileName: r};
    expect(rows.keys, {'Vol 1.epub', 'Vol 2.epub'}, reason: 'only this folder\'s volumes');
    expect((rows['Vol 2.epub']!.missing, rows['Vol 2.epub']!.sha256, rows['Vol 2.epub']!.size, rows['Vol 2.epub']!.modifiedMs), (true, 'def', -1, null), reason: 'kept, only marked');
    expect(rows['Vol 1.epub']!.missing, isFalse);
    await d.saveLocalVolume(rows['Vol 1.epub']!.copyWith(sha256: 'new'));
    expect((await d.localVolumes('local', 'Overlord')).firstWhere((r) => r.fileName == 'Vol 1.epub').sha256, 'new', reason: 'saving again replaces');
    await d.clearLocalVolumes();
    expect(await d.localVolumeCount(), 0, reason: 'forgotten');
    await db.close();
  });

  test('migration 7 -> 8: the Local setting becomes the book folder "local", and its volumes are kept under it', () async {
    final dir = await Directory.systemTemp.createTemp('yx_migration8_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/app.db');

    var db = AppDatabase.open(file);
    await asVersion7(db);
    await db.customStatement("INSERT INTO local_volume VALUES ('Overlord', 'Vol 1.epub', 1000, 5, 'abc', '{\"x\":1}', 0)");
    await db.customStatement("INSERT INTO local_volume VALUES ('Overlord', 'Vol 2.epub', -1, NULL, 'def', '{}', 1)");
    await db.settingsDao.setSetting('localSource', {'enabled': true, 'folderId': 'content://tree/primary%3ABooks', 'display': 'primary:Books'});
    await db.settingsDao.setSetting('other', 1);
    await db.customStatement('PRAGMA user_version = 7');
    await db.close();

    db = AppDatabase.open(file); // upgrades
    expect((await db.customSelect('PRAGMA user_version').getSingle()).data.values.single, 8);
    final d = db.sourcesDao;
    final folder = (await d.bookFolders()).single;
    expect((folder.id, folder.name, folder.kind, folder.location, folder.display, folder.username, folder.enabled, folder.position),
        ('local', 'Local', 'device', 'content://tree/primary%3ABooks', 'primary:Books', null, true, 0));
    expect(await db.settingsDao.getSetting('localSource'), isNull, reason: 'the old setting is gone');
    expect(await db.settingsDao.getSetting('other'), 1, reason: 'other settings untouched');
    final rows = {for (final r in await d.localVolumes('local', 'Overlord')) r.fileName: r};
    expect((rows['Vol 1.epub']!.sha256, rows['Vol 1.epub']!.book, rows['Vol 1.epub']!.size, rows['Vol 1.epub']!.missing), ('abc', '{"x":1}', 1000, false));
    expect((rows['Vol 2.epub']!.modifiedMs, rows['Vol 2.epub']!.missing), (null, true));

    // Two folders can hold novels with the same name.
    await d.saveBookFolder(BookFolderCompanion.insert(id: 'folder:1', name: 'NAS', kind: 'webdav', location: const Value('https://nas/books/'), position: await d.nextBookFolderPosition()));
    await d.saveLocalVolume(const LocalVolumeRow(folderId: 'folder:1', novelFolder: 'Overlord', fileName: 'Vol 1.epub', size: 1, modifiedMs: 1, sha256: 'nas', book: '{}', missing: false));
    expect((await d.localVolumes('folder:1', 'Overlord')).single.sha256, 'nas');
    expect((await d.localVolumes('local', 'Overlord')), hasLength(2));
    expect((await d.bookFolders()).map((f) => (f.id, f.position)), [('local', 0), ('folder:1', 1)]);
    await d.deleteBookFolder('folder:1');
    expect((await d.bookFolders()).map((f) => f.id), ['local']);
    expect(await d.localVolumeCount(), 2, reason: "only the deleted folder's volumes go");
    await db.close();
  });

  test('migration 7 -> 8 with Local never set up: no book folder', () async {
    final dir = await Directory.systemTemp.createTemp('yx_migration8b_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/app.db');
    var db = AppDatabase.open(file);
    await asVersion7(db);
    await db.settingsDao.setSetting('localSource', {'enabled': false});
    await db.customStatement('PRAGMA user_version = 7');
    await db.close();
    db = AppDatabase.open(file);
    expect(await db.sourcesDao.bookFolders(), isEmpty);
    expect(await db.settingsDao.getSetting('localSource'), isNull);
    await db.close();
  });
}

/// Puts the chapter table back as it was before v5 (column `page`, the old index).
Future<void> asVersion4Chapters(AppDatabase db) async {
  await asVersion5(db);
  await db.customStatement('DROP INDEX chapter_order');
  await db.customStatement('ALTER TABLE chapter RENAME COLUMN section TO page');
  await db.customStatement('CREATE INDEX chapter_order ON chapter (novel_id, page, position)');
}

/// Removes what version 6 added (the image tables).
Future<void> asVersion5(AppDatabase db) async {
  await asVersion6(db);
  await db.customStatement('DROP TABLE chapter_image');
  await db.customStatement('DROP TABLE saved_image');
}

/// Removes what version 7 added (the Local volumes table).
Future<void> asVersion6(AppDatabase db) async {
  await asVersion7(db);
  await db.customStatement('DROP TABLE local_volume');
}

/// Puts back what version 8 changed: no book folders, volumes keyed without a folder.
Future<void> asVersion7(AppDatabase db) async {
  await db.customStatement('DROP TABLE book_folder');
  await db.customStatement('DROP TABLE local_volume');
  await db.customStatement('CREATE TABLE local_volume (novel_folder TEXT NOT NULL, file_name TEXT NOT NULL, size INTEGER NOT NULL, '
      'modified_ms INTEGER NULL, sha256 TEXT NOT NULL, book TEXT NOT NULL, '
      'missing INTEGER NOT NULL DEFAULT 0 CHECK ("missing" IN (0, 1)), PRIMARY KEY (novel_folder, file_name))');
}
