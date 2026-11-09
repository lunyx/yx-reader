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
}
