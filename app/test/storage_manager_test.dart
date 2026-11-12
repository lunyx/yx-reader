import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/core/storage_manager.dart';
import 'package:yx_reader/settings/app_settings.dart';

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

  test('usage by kind: downloads and saved-as-read chapters are counted apart', () async {
    await save('/d1', DownloadOrigin.manual);
    for (var i = 1; i <= 4; i++) {
      await save('/s$i', DownloadOrigin.read);
    }
    final u = await storage().usage();
    expect((u.downloadedChapters, u.savedChapters), (1, 4));
    expect(u.totalBytes, u.downloadedBytes + u.savedBytes + u.coverBytes + u.databaseBytes);
    expect(Directory('${dir.path}/downloads').listSync(recursive: true).whereType<File>().length, 5);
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

  test('saved chapters of novels not in the library are removed once unused for 30 days; library novels, downloads and recently read novels are kept', () async {
    await services.dispose();
    var now = DateTime.utc(2026, 11, 1);
    services = await AppServices.create(
        db: AppDatabase.memory(clock: () => now), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
    final lib = services.db.libraryDao;
    final preview = await lib.upsertNovel(const NovelInput(pluginId: 'p', path: '/a', name: 'Preview'));
    final reading = await lib.upsertNovel(const NovelInput(pluginId: 'p', path: '/b', name: 'Reading'));
    final inLib = await lib.upsertNovel(const NovelInput(pluginId: 'p', path: '/c', name: 'Library'));
    await lib.setInLibrary(inLib, true);
    Future<void> put(String n, String path, DownloadOrigin o) => services.novels.saveChapter(n, path, '<p>x</p>', o);
    await put(preview, '/old', DownloadOrigin.read);
    await put(preview, '/dl', DownloadOrigin.manual);
    await put(inLib, '/lib', DownloadOrigin.read);
    await put(reading, '/r1', DownloadOrigin.read);

    now = now.add(const Duration(days: 20));
    await lib.savePosition(reading, '/r1', const TextAnchor(offset: 1, length: 3, prefix: '', suffix: '')); // read on day 20
    now = now.add(const Duration(days: 15)); // day 35: saved 35 days ago, but 'Reading' was read 15 days ago
    expect(await services.storage.cleanStaleSaved(), 1);
    expect((await services.db.downloadsDao.allDownloads()).map((r) => r.chapterPath).toSet(), {'/dl', '/lib', '/r1'});

    now = now.add(const Duration(days: 20)); // day 55: nothing read for 35 days
    expect(await services.storage.cleanStaleSaved(), 1, reason: 'now the formerly read novel too');
    expect((await services.db.downloadsDao.allDownloads()).map((r) => r.chapterPath).toSet(), {'/dl', '/lib'});
  });

  test('the "also for novels not in your library" switch: off by default, only matters while saving is on', () {
    const s = ReaderSettings();
    expect(s.savesChapter(inLibrary: true), isTrue);
    expect(s.savesChapter(inLibrary: false), isFalse, reason: 'previews are not saved by default');
    expect(s.copyWith(saveChaptersOutsideLibrary: true).savesChapter(inLibrary: false), isTrue);
    expect(s.copyWith(saveChaptersAsRead: false, saveChaptersOutsideLibrary: true).savesChapter(inLibrary: true), isFalse);
    expect(ReaderSettings.fromJson(s.copyWith(saveChaptersOutsideLibrary: true).toJson()).saveChaptersOutsideLibrary, isTrue);
    expect(ReaderSettings.fromJson(null).saveChaptersOutsideLibrary, isFalse);
  });
}
