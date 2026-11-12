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

  // The plugin's chapter list; the chapter at [lockedPath] shows a lock until unlocked.
  Future<void> setPlugin(List<String> list, {String? lockedPath}) async {
    final code = _plugin
        .replaceFirst("['/c1', '/c2', '/c3']", '[${list.map((c) => "'$c'").join(', ')}]')
        .replaceFirst("name: 'Chapter ' + p.slice(2)", "name: 'Chapter ' + p.slice(2) + (p === '${lockedPath ?? ''}' ? ' \u{1F512}' : '')");
    await services.plugins.uninstall('p').catchError((_) {});
    await services.db.sourcesDao.savePlugin(pluginId: 'p', name: 'P', version: '1.0.0', code: code);
  }

  Future<void> setAutoDownload(bool on) =>
      services.db.settingsDao.setSetting(updateSettingsKey, UpdateSettings(autoDownload: on).toJson());

  /// Waits for the download queue to finish what it was given.
  Future<void> queueDrained() async {
    for (var i = 0; i < 100; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (services.downloads.allProgress.isEmpty) return;
    }
  }

  Future<String> startedLibraryNovel({bool started = true}) async {
    final first = await services.novels.refreshAndCount('p', '/n');
    await services.db.libraryDao.setInLibrary(first.id, true);
    if (started) await services.db.libraryDao.setRead(first.id, ['/c1'], read: true);
    return first.id;
  }

  group('a chapter that becomes locked after it was saved', () {
    test('keeps its full saved copy: a refresh does not replace it, and reading and re-downloading never fetch the preview', () async {
      final id = await startedLibraryNovel();
      final novel = (await services.db.libraryDao.novelById(id))!;
      await services.novels.saveChapter(id, '/c2', '<p>full text, manual</p>', DownloadOrigin.manual);
      await services.novels.saveChapter(id, '/c3', '<p>full text, read</p>', DownloadOrigin.read);
      await setAutoDownload(true);

      // The account lost access to both (login expired, or another source): the list now shows them locked.
      final locked = _plugin.replaceFirst("name: 'Chapter ' + p.slice(2)", "name: 'Chapter ' + p.slice(2) + (p === '/c2' || p === '/c3' ? ' \u{1F512}' : '')");
      await services.plugins.uninstall('p');
      await services.db.sourcesDao.savePlugin(pluginId: 'p', name: 'P', version: '1.0.0', code: locked);
      await services.novels.refreshNovel('p', '/n');
      await queueDrained();

      for (final c in ['/c2', '/c3']) {
        expect(await services.db.downloadsDao.downloadOf(id, c), isNotNull, reason: '$c: the saved copy is kept');
      }
      expect(await services.novels.chapterHtml(novel, '/c2', saveAsRead: true), '<p>full text, manual</p>');
      expect(await services.novels.chapterHtml(novel, '/c3', saveAsRead: true), '<p>full text, read</p>');
      await expectLater(services.novels.downloadAgain(novel, '/c3'), throwsStateError, reason: 'locked: would only fetch the preview');
      expect((await services.db.downloadsDao.downloadOf(id, '/c3'))!.origin, DownloadOrigin.read);
    });

    test('a locked chapter without a saved copy is not saved when opened (only a preview comes back)', () async {
      await setPlugin(['/c1', '/c2', '/c3'], lockedPath: '/c2');
      final id = await startedLibraryNovel();
      final novel = (await services.db.libraryDao.novelById(id))!;
      expect(await services.novels.chapterHtml(novel, '/c2', saveAsRead: true), '<p>text</p>');
      expect(await services.db.downloadsDao.downloadOf(id, '/c2'), isNull);
    });
  });

  group('automatic download of new chapters follows any refresh', () {
    test('a library update downloads the new unlocked chapters of a started novel; locked ones are skipped', () async {
      final id = await startedLibraryNovel();
      await setAutoDownload(true);
      await setPlugin(['/c1', '/c2', '/c3', '/c4', '/c5'], lockedPath: '/c5');

      await services.updater.run(const UpdateSettings());
      await queueDrained();
      final c4 = await services.db.downloadsDao.downloadOf(id, '/c4');
      expect(c4, isNotNull, reason: 'the unlocked new chapter was downloaded');
      expect(c4!.origin, DownloadOrigin.manual, reason: 'a download, so the storage limit never removes it');
      expect(await services.db.downloadsDao.downloadOf(id, '/c5'), isNull, reason: 'locked: only a preview exists');
      expect(await services.db.downloadsDao.downloadOf(id, '/c2'), isNull, reason: 'not new');
      expect((await services.db.updatesDao.watchUpdates().first).map((e) => e.chapterPath), ['/c4', '/c5'], reason: 'both on the Updates tab');
    });

    test('a chapter that unlocks is downloaded too (its preview is dropped), and is not a new chapter', () async {
      await setPlugin(['/c1', '/c2', '/c3'], lockedPath: '/c2');
      final id = await startedLibraryNovel();
      await setAutoDownload(true);
      await setPlugin(['/c1', '/c2', '/c3']); // c2 unlocked on the site
      final result = await services.novels.refreshAndCount('p', '/n');
      await queueDrained();
      expect(result.newChapters, 0, reason: 'unlocking is not a new chapter');
      final c2 = await services.db.downloadsDao.downloadOf(id, '/c2');
      expect(c2?.origin, DownloadOrigin.manual, reason: 'downloaded automatically');
      expect(await services.db.downloadsDao.downloadOf(id, '/c3'), isNull, reason: 'nothing else is fetched');
    });

    test('a manual refresh of a started novel does the same', () async {
      final id = await startedLibraryNovel();
      await setAutoDownload(true);
      await setPlugin(['/c1', '/c2', '/c3', '/c4']);
      await services.novels.refreshNovel('p', '/n');
      await queueDrained();
      expect(await services.db.downloadsDao.downloadOf(id, '/c4'), isNotNull);
    });

    test('nothing is downloaded when the setting is off, or the novel is not started', () async {
      final id = await startedLibraryNovel();
      await setAutoDownload(false);
      await setPlugin(['/c1', '/c2', '/c3', '/c4']);
      await services.novels.refreshNovel('p', '/n');
      await queueDrained();
      expect(await services.db.downloadsDao.downloadOf(id, '/c4'), isNull, reason: 'setting off');

      await services.db.libraryDao.resetProgress(id); // no longer started
      await setAutoDownload(true);
      await setPlugin(['/c1', '/c2', '/c3', '/c4', '/c5']);
      await services.novels.refreshNovel('p', '/n');
      await queueDrained();
      expect(await services.db.downloadsDao.downloadOf(id, '/c5'), isNull, reason: 'not started');
    });
  });
}
