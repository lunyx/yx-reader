import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/core/storage_manager.dart';

void main() {
  late AppServices services;
  late Directory dir;
  late String novel;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('yx_storage_test');
    services = await AppServices.create(
        db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
    novel = await services.db.libraryDao.upsertNovel(const NovelInput(pluginId: 'p', path: '/n', name: 'N'));
  });
  tearDown(() async {
    await services.dispose();
    await dir.delete(recursive: true);
  });

  // Incompressible-ish text, so sizes are predictable enough.
  String chapter(int n, int kb) => List.generate(kb * 64, (i) => '${(i * 7919 + n * 104729) % 1000003} ').join();

  Future<void> save(String path, DownloadOrigin o, {int kb = 100}) async {
    await services.novels.saveChapter(novel, path, chapter(path.hashCode, kb), o);
    await Future<void>.delayed(const Duration(milliseconds: 5)); // distinct timestamps
  }

  StorageManager storage() => services.storage;

  test('usage by kind; the saved-chapters limit removes the oldest saved first and never downloads', () async {
    await save('/d1', DownloadOrigin.manual);
    for (var i = 1; i <= 4; i++) {
      await save('/s$i', DownloadOrigin.read);
    }
    final before = await storage().usage();
    expect((before.downloadedChapters, before.savedChapters), (1, 4));
    final each = before.savedBytes ~/ 4;

    // A limit with room for about two and a half saved chapters.
    expect(await storage().enforceSavedLimit(limitBytes: (each * 2.5).round()), 2);
    final left = (await services.db.downloadsDao.allDownloads()).map((r) => r.chapterPath).toSet();
    expect(left, contains('/d1'), reason: 'downloads are never removed automatically');
    expect(left, contains('/s4'), reason: 'the newest saved chapter is kept');
    expect(left, isNot(contains('/s1')), reason: 'the oldest goes first');
    expect((await storage().usage()).savedBytes, lessThanOrEqualTo((each * 2.5).round() + 64));

    await storage().setSavedLimitMb(1);
    expect(await storage().savedLimitMb(), 1);
    await storage().setSavedLimitMb(null);
    expect(await storage().savedLimitMb(), isNull);
    expect(Directory('${dir.path}/downloads').listSync(recursive: true).whereType<File>().length, left.length,
        reason: 'files are deleted with their entries');
  });

  test('delete saved chapters; delete read chapters (downloads too)', () async {
    await save('/d1', DownloadOrigin.manual, kb: 1);
    await save('/d2', DownloadOrigin.manual, kb: 1);
    await save('/s1', DownloadOrigin.read, kb: 1);
    await save('/s2', DownloadOrigin.read, kb: 1);
    await services.db.libraryDao.setRead(novel, ['/d1', '/s2'], read: true);

    expect(await storage().deleteReadChapters(), 2);
    expect((await services.db.downloadsDao.allDownloads()).map((r) => r.chapterPath).toSet(), {'/d2', '/s1'});
    expect(await storage().deleteSavedChapters(), 1);
    expect((await services.db.downloadsDao.allDownloads()).map((r) => r.chapterPath), ['/d2']);
  });

  test('cleanup removes stray files (not fresh ones) and entries whose file is gone', () async {
    await save('/a', DownloadOrigin.manual, kb: 1);
    await save('/b', DownloadOrigin.manual, kb: 1);
    final rows = {for (final r in await services.db.downloadsDao.allDownloads()) r.chapterPath: r};
    await File('${dir.path}/downloads/${rows['/b']!.filePath}').delete();
    final stray = File('${dir.path}/downloads/x/stray.html.gz')..createSync(recursive: true);
    final fresh = File('${dir.path}/downloads/x/fresh.html.gz')..createSync(recursive: true);
    stray.setLastModifiedSync(DateTime.now().subtract(const Duration(hours: 1)));

    final r = await storage().cleanOrphans();
    expect((r.files, r.entries), (1, 1));
    expect(stray.existsSync(), isFalse);
    expect(fresh.existsSync(), isTrue, reason: 'may be a save in progress');
    expect((await services.db.downloadsDao.allDownloads()).map((r) => r.chapterPath), ['/a']);
  });

  test('covers: size and clear', () async {
    final covers = Directory('${dir.path}/covers')..createSync(recursive: true);
    File('${covers.path}/abc').writeAsBytesSync(List.filled(1000, 1));
    expect((await storage().usage()).coverBytes, 1000);
    await services.covers.clear();
    expect((await storage().usage()).coverBytes, 0);
  });
}
