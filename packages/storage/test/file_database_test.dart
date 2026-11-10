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

  test('migration 1 -> 2 adds the update log and keeps existing data', () async {
    final dir = await Directory.systemTemp.createTemp('yx_migration_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/app.db');

    // A version-1 database: today's schema without the v2 table, user_version 1.
    var db = AppDatabase.open(file);
    final id = await db.libraryDao.upsertNovel(novelInput('/n'));
    await db.libraryDao.replaceChapters(id, chapters(3));
    await db.libraryDao.setRead(id, ['/c/0'], read: true);
    await db.customStatement('DROP INDEX update_log_found');
    await db.customStatement('DROP TABLE update_log');
    await db.customStatement('PRAGMA user_version = 1');
    await db.close();

    db = AppDatabase.open(file); // upgrades
    expect((await db.customSelect('PRAGMA user_version').getSingle()).data.values.single, 2);
    expect(await db.libraryDao.novelById(id), isNotNull, reason: 'existing data kept');
    expect((await db.libraryDao.watchChapters(id).first).where((c) => c.read), hasLength(1));
    expect(await db.updatesDao.record(id, ['/c/2']), 1, reason: 'the new table works');
    expect((await db.updatesDao.watchUpdates().first).map((e) => e.chapterPath), ['/c/2']);
    final index = await db.customSelect("SELECT name FROM sqlite_master WHERE type = 'index' AND name = 'update_log_found'").get();
    expect(index, hasLength(1), reason: 'and its index');
    await db.close();

    db = AppDatabase.open(file); // already current: nothing to do
    expect((await db.updatesDao.watchUpdates().first), hasLength(1));
    await db.close();
  });
}
