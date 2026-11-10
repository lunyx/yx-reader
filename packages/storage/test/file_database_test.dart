import 'dart:io';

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

  test('migration 1 -> 4 (through 2 and 3) adds the update log, fetch times and the category flag, keeping existing data', () async {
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
    await db.customStatement('PRAGMA user_version = 1');
    await db.close();

    db = AppDatabase.open(file); // upgrades
    expect((await db.customSelect('PRAGMA user_version').getSingle()).data.values.single, 4);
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
    await db.customStatement('PRAGMA user_version = 2');
    await db.close();

    db = AppDatabase.open(file);
    expect((await db.customSelect('PRAGMA user_version').getSingle()).data.values.single, 4);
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
    await db.customStatement('PRAGMA user_version = 3');
    await db.close();

    db = AppDatabase.open(file);
    expect((await db.customSelect('PRAGMA user_version').getSingle()).data.values.single, 4);
    final categories = await db.categoriesDao.watchCategories().first;
    expect(categories.map((c) => (c.name, c.excludeFromUpdates)), [('Reading', false)], reason: 'kept, not excluded');
    expect(await db.categoriesDao.categoriesOf(novelId), {cat}, reason: 'membership kept');
    await db.categoriesDao.setExcludeFromUpdates(cat, true);
    expect(await db.categoriesDao.isNovelExcluded(novelId), isTrue);
    await db.close();
  });
}
