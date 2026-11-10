// New chapters found by a refresh, with a local test plugin; each test sets
// the chapter list by re-saving the plugin with a different starting list.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/settings/app_settings.dart';

const _plugin = r'''
globalThis.chapters = ['/c1', '/c2', '/c3'];
exports.default = {
  id: 'p', name: 'P', site: 'https://p.example/', version: '1.0.0',
  popularNovels: async () => [], searchNovels: async () => [],
  parseNovel: async (path) => ({ path, name: 'Novel', status: 'Ongoing',
    chapters: globalThis.chapters.map((p) => ({ name: 'Chapter ' + p.slice(2), path: p })) }),
  parseChapter: async () => '<p>text</p>',
};''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized(); // the notification checks the app's lifecycle
  late AppServices services;
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('yx_new_chapters');
    services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
    await services.db.sourcesDao.savePlugin(pluginId: 'p', name: 'P', version: '1.0.0', code: _plugin);
  });
  tearDown(() async {
    await services.dispose();
    await dir.delete(recursive: true);
  });

  // Each parseNovel call returns the chapter list the test chose: reload the
  // plugin with a different starting list.
  Future<void> setChapters(List<String> list) async {
    final code = _plugin.replaceFirst("['/c1', '/c2', '/c3']", '[${list.map((c) => "'$c'").join(', ')}]');
    await services.db.sourcesDao.savePlugin(pluginId: 'p', name: 'P', version: '1.0.0', code: code);
    await services.plugins.uninstall('p').catchError((_) {});
    await services.db.sourcesDao.savePlugin(pluginId: 'p', name: 'P', version: '1.0.0', code: code);
  }

  Future<List<String>> logged() async => (await services.db.updatesDao.watchUpdates().first).map((e) => e.chapterPath).toList();

  test('first fetch records nothing; later new chapters of a library novel are recorded and counted', () async {
    final first = await services.novels.refreshAndCount('p', '/n');
    expect(first.newChapters, 0, reason: 'a novel fetched for the first time has no "new" chapters');
    await services.db.libraryDao.setInLibrary(first.id, true);

    await setChapters(['/c1', '/c2', '/c3', '/c4', '/c5']);
    final second = await services.novels.refreshAndCount('p', '/n');
    expect(second.newChapters, 2);
    expect(second.newPaths, ['/c4', '/c5'], reason: 'in reading order');
    expect(await logged(), ['/c4', '/c5']);

    final third = await services.novels.refreshAndCount('p', '/n');
    expect(third.newChapters, 0, reason: 'nothing new since the last fetch');
    expect(await logged(), ['/c4', '/c5']);
  });

  test('a novel that is not in the library counts new chapters but records nothing', () async {
    await services.novels.refreshAndCount('p', '/n');
    await setChapters(['/c1', '/c2', '/c3', '/c4']);
    final r = await services.novels.refreshAndCount('p', '/n');
    expect(r.newChapters, 1);
    expect(await logged(), isEmpty);
  });

  test('a source that rewrote its chapter paths does not flood the updates', () async {
    final first = await services.novels.refreshAndCount('p', '/n');
    await services.db.libraryDao.setInLibrary(first.id, true);
    await setChapters(['/ch/1', '/ch/2', '/ch/3']); // same chapters, new paths
    // Too few old chapters (3) to judge: these count as new...
    expect((await services.novels.refreshAndCount('p', '/n')).newChapters, 3);
    // ...but with a longer list, a total rewrite is recognized.
    await setChapters([for (var i = 1; i <= 10; i++) '/old/$i']);
    await services.novels.refreshAndCount('p', '/n');
    await services.db.updatesDao.clear();
    await setChapters([for (var i = 1; i <= 10; i++) '/new/$i']);
    final rewritten = await services.novels.refreshAndCount('p', '/n');
    expect(rewritten.newChapters, 0, reason: 'none of the old chapters remain: paths were rewritten');
    expect(await logged(), isEmpty);
  });

  test('end to end: with auto-download on, new unlocked chapters of a started novel are downloaded; locked ones skipped', () async {
    final first = await services.novels.refreshAndCount('p', '/n');
    await services.db.libraryDao.setInLibrary(first.id, true);
    await services.db.libraryDao.setRead(first.id, ['/c1'], read: true); // started

    // Two new chapters; /c5 is locked until the account unlocks it.
    final code = _plugin
        .replaceFirst("['/c1', '/c2', '/c3']", "['/c1', '/c2', '/c3', '/c4', '/c5']")
        .replaceFirst("name: 'Chapter ' + p.slice(2)", "name: 'Chapter ' + p.slice(2) + (p === '/c5' ? ' \u{1F512}' : '')");
    await services.plugins.uninstall('p').catchError((_) {});
    await services.db.sourcesDao.savePlugin(pluginId: 'p', name: 'P', version: '1.0.0', code: code);

    await services.updater.run(const UpdateSettings(autoDownload: true));
    // The queue downloads one chapter at a time after the update; wait for it.
    for (var i = 0; i < 100 && (services.downloads.allProgress.isNotEmpty || await services.db.downloadsDao.downloadOf(first.id, '/c4') == null); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(await services.db.downloadsDao.downloadOf(first.id, '/c4'), isNotNull, reason: 'the unlocked new chapter was downloaded');
    final c4 = await services.db.downloadsDao.downloadOf(first.id, '/c4');
    expect(c4!.origin, DownloadOrigin.manual, reason: 'a download, so the storage limit never removes it');
    expect(await services.db.downloadsDao.downloadOf(first.id, '/c5'), isNull, reason: 'locked: only a preview exists');
    expect(await services.db.downloadsDao.downloadOf(first.id, '/c2'), isNull, reason: 'not new');
    expect((await services.db.updatesDao.watchUpdates().first).map((e) => e.chapterPath), ['/c4', '/c5'],
        reason: 'both still show on the Updates tab');
  });
}
