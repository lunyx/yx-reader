import 'package:storage/storage.dart';
import 'package:test/test.dart';

import 'support.dart';

void main() {
  late TestEnv env;
  setUp(() => env = setUpDb());

  test('categories: ordering, rename, reorder, delete tombstones memberships', () async {
    final c = env.db.categoriesDao;
    final a = await c.createCategory(' Reading ');
    final b = await c.createCategory('Done');
    await c.renameCategory(b, 'Finished');
    await c.reorderCategories([b, a]);
    expect((await c.watchCategories().first).map((x) => (x.name, x.sort)), [('Finished', 0), ('Reading', 1)]);

    final novel = await env.db.libraryDao.upsertNovel(novelInput('/n'));
    await c.setNovelCategories(novel, {a, b});
    await c.setNovelCategories(novel, {a});
    expect(await c.categoriesOf(novel), {a});
    await c.setNovelCategories(novel, {a, b}); // revives the tombstoned link
    expect(await c.categoriesOf(novel), {a, b});
    await c.deleteCategory(b);
    expect(await c.categoriesOf(novel), {a});
    expect((await c.watchCategories().first).map((x) => x.name), ['Reading']);
  });

  test('categories: ensure by name (ignoring case), the update flag, counts, and what the library reports', () async {
    final c = env.db.categoriesDao;
    final lib = env.db.libraryDao;
    final reading = await c.ensureCategory('Reading');
    expect(await c.ensureCategory('  reading '), reading, reason: 'the same category, whatever the case or spaces');
    final dropped = await c.ensureCategory('Dropped');
    expect((await c.watchCategories().first).map((x) => x.name), ['Reading', 'Dropped']);

    final a = await lib.upsertNovel(novelInput('/a', name: 'A'));
    final b = await lib.upsertNovel(novelInput('/b', name: 'B'));
    final loose = await lib.upsertNovel(novelInput('/c', name: 'C'));
    for (final id in [a, b, loose]) {
      await lib.setInLibrary(id, true);
    }
    await c.setNovelCategories(a, {reading});
    await c.setNovelCategories(b, {reading, dropped});
    expect(await c.countNovels(reading), 2);
    expect(await c.countNovels(dropped), 1);

    expect(await c.isNovelExcluded(b), isFalse, reason: 'nothing is excluded yet');
    await c.setExcludeFromUpdates(dropped, true);
    expect(await c.isNovelExcluded(a), isFalse);
    expect(await c.isNovelExcluded(b), isTrue, reason: 'in an excluded category, even with another one');
    expect(await c.isNovelExcluded(loose), isFalse);

    final library = {for (final n in await lib.watchLibrary().first) n.novel.name: n};
    expect(library['A']!.categoryIds, {reading});
    expect(library['B']!.categoryIds, {reading, dropped});
    expect(library['C']!.categoryIds, isEmpty, reason: 'Default');
    expect((library['A']!.inExcludedCategory, library['B']!.inExcludedCategory, library['C']!.inExcludedCategory), (false, true, false));

    expect(await c.watchCategoryNamesOf(b).first, ['Reading', 'Dropped'], reason: 'names in category order');
    await c.reorderCategories([dropped, reading]);
    expect(await c.watchCategoryNamesOf(b).first, ['Dropped', 'Reading']);
    expect(await c.watchCategoryNamesOf(loose).first, isEmpty);

    await c.deleteCategory(dropped);
    expect(await c.isNovelExcluded(b), isFalse, reason: 'a deleted category no longer excludes');
    expect(await c.watchCategoryNamesOf(b).first, ['Reading']);
    expect((await lib.watchLibrary().first).firstWhere((n) => n.novel.name == 'B').categoryIds, {reading});
  });

  test('custom title and cover: set, trimmed, and reset to the source by blank or null', () async {
    final lib = env.db.libraryDao;
    final id = await lib.upsertNovel(novelInput('/n', name: 'Source title'));
    await lib.setCustomName(id, '  My title ');
    await lib.setCustomCover(id, ' https://img.example/c.jpg ');
    var n = (await lib.novelById(id))!;
    expect((n.customName, n.customCover), ('My title', 'https://img.example/c.jpg'));
    expect(n.name, 'Source title', reason: 'the source value is kept');
    await lib.upsertNovel(novelInput('/n', name: 'Renamed by source'));
    n = (await lib.novelById(id))!;
    expect((n.customName, n.name), ('My title', 'Renamed by source'), reason: 'a refresh does not touch the override');
    await lib.setCustomName(id, '   ');
    await lib.setCustomCover(id, null);
    n = (await lib.novelById(id))!;
    expect((n.customName, n.customCover), (null, null));
  });

  test('repositories and plugins', () async {
    final s = env.db.sourcesDao;
    await s.addRepository('https://repo/plugins.min.json');
    await s.removeRepository('https://repo/plugins.min.json');
    expect(await s.watchRepositories().first, isEmpty);
    await s.addRepository('https://repo/plugins.min.json');
    expect((await s.watchRepositories().first).single.enabled, isTrue);

    await s.savePlugin(pluginId: 'anf.net', name: 'AllNovelFull', version: '2.3.5', code: 'v1');
    env.advance(const Duration(days: 1));
    await s.savePlugin(pluginId: 'anf.net', name: 'AllNovelFull', version: '2.3.6', code: 'v2');
    final p = (await s.installedPluginById('anf.net'))!;
    expect((p.version, p.code, p.installedAt), ('2.3.6', 'v2', DateTime.utc(2026, 11, 9, 12)));
    await s.uninstallPlugin('anf.net');
    expect(await s.installedPluginById('anf.net'), isNull);
  });

  test('settings round-trip JSON; novel settings are per key', () async {
    final s = env.db.settingsDao;
    await s.setSetting('reader.fontSize', 18);
    await s.setSetting('theme', {'mode': 'amoled'});
    expect(await s.getSetting('reader.fontSize'), 18);
    expect(await s.getSetting('theme'), {'mode': 'amoled'});
    await s.setSetting('theme', null);
    expect(await s.getSetting('theme'), isNull);

    final novel = await env.db.libraryDao.upsertNovel(novelInput('/n'));
    await s.setNovelSetting(novel, 'chapterSort', 'desc');
    await s.setNovelSetting(novel, 'showDownloadedOnly', true);
    expect(await s.novelSettings(novel), {'chapterSort': 'desc', 'showDownloadedOnly': true});
  });

  test('downloads: manual is never downgraded; eviction offers only saved-as-read, oldest first', () async {
    final d = env.db.downloadsDao;
    final novel = await env.db.libraryDao.upsertNovel(novelInput('/n'));
    Future<void> rec(String path, DownloadOrigin o, int size) =>
        d.recordDownload(novelId: novel, chapterPath: path, filePath: 'f$path', sizeBytes: size, origin: o);
    await rec('/1', DownloadOrigin.read, 100);
    env.advance(const Duration(minutes: 1));
    await rec('/2', DownloadOrigin.manual, 200);
    env.advance(const Duration(minutes: 1));
    await rec('/3', DownloadOrigin.read, 300);
    await rec('/2', DownloadOrigin.read, 250); // re-saved when read: stays manual
    expect((await d.downloadOf(novel, '/2'))!.origin, DownloadOrigin.manual);
    expect(await d.totalSize(), 650);
    expect(await d.totalSize(origin: DownloadOrigin.read), 400);
    expect((await d.oldestReadDownloads(10)).map((r) => r.chapterPath), ['/1', '/3']);
    await d.markManual(novel, ['/3']);
    expect((await d.downloadOf(novel, '/3'))!.filePath, 'f/3', reason: 'the file entry is kept');
    expect((await d.oldestReadDownloads(10)).map((r) => r.chapterPath), ['/1']);
  });

  test('downloads: usage per novel (largest first) and downloads of read chapters', () async {
    final d = env.db.downloadsDao;
    final lib = env.db.libraryDao;
    final a = await lib.upsertNovel(novelInput('/a'));
    final b = await lib.upsertNovel(novelInput('/b'));
    Future<void> rec(String novel, String path, DownloadOrigin o, int size) =>
        d.recordDownload(novelId: novel, chapterPath: path, filePath: '$novel$path', sizeBytes: size, origin: o);
    await rec(a, '/1', DownloadOrigin.manual, 100);
    await rec(a, '/2', DownloadOrigin.read, 50);
    await rec(b, '/1', DownloadOrigin.read, 500);
    final c = await lib.upsertNovel(novelInput('/c')); // read, nothing stored
    await lib.setRead(c, ['/9'], read: true);
    await lib.upsertNovel(novelInput('/d')); // untouched: not listed
    final usage = await d.usageByNovel();
    expect(usage.map((u) => (u.novelId, u.chapters, u.bytes, u.manualChapters, u.readChapters, u.hasProgress)),
        [(b, 1, 500, 0, 0, false), (a, 2, 150, 1, 0, false), (c, 0, 0, 0, 1, true)]);

    await lib.setRead(a, ['/1'], read: true);
    await lib.setRead(b, ['/2'], read: true); // not downloaded
    expect((await d.downloadsOfReadChapters()).map((r) => (r.novelId, r.chapterPath)), [(a, '/1')]);
  });

  test('updates: recorded once, newest first then in reading order, only listed chapters and read state', () async {
    final lib = env.db.libraryDao;
    final u = env.db.updatesDao;
    final a = await lib.upsertNovel(novelInput('/a', name: 'A'));
    final b = await lib.upsertNovel(novelInput('/b', name: 'B'));
    await lib.replaceChapters(a, chapters(5, prefix: '/a'));
    await lib.replaceChapters(b, chapters(3, prefix: '/b'));

    expect(await u.record(a, ['/a/3', '/a/4']), 2);
    env.advance(const Duration(hours: 2));
    expect(await u.record(b, ['/b/2']), 1);
    expect(await u.record(a, ['/a/4', '/a/9']), 1, reason: '/a/4 was already recorded; /a/9 is new');
    await lib.setRead(a, ['/a/3'], read: true);

    final list = await u.watchUpdates().first;
    // /a/9 isn't in the chapter list, so it's left out.
    expect(list.map((e) => (e.novel.name, e.chapterPath, e.read)), [('B', '/b/2', false), ('A', '/a/3', true), ('A', '/a/4', false)]);
    expect(list.first.foundAt.isAfter(list.last.foundAt), isTrue);
    expect(list.first.chapterName, 'Chapter 3');

    await u.deleteOlderThan(env.time.subtract(const Duration(hours: 1)));
    expect((await u.watchUpdates().first).map((e) => e.chapterPath), ['/b/2'],
        reason: 'the 2-hour-old entries went, including /a/4: it was first recorded then (the second record kept that entry)');
    await u.clear();
    expect(await u.watchUpdates().first, isEmpty);
  });

  test('updates: removed with their novel; cleanup drops entries older than 60 days', () async {
    final lib = env.db.libraryDao;
    final n = await lib.upsertNovel(novelInput('/n'));
    await lib.replaceChapters(n, chapters(2));
    await env.db.updatesDao.record(n, ['/c/1']);
    env.advance(const Duration(days: 61));
    await lib.setInLibrary(n, true); // keep the novel itself through cleanup
    await env.db.maintenanceDao.cleanUp();
    expect(await env.db.updatesDao.watchUpdates().first, isEmpty);
  });

  test('plugin storage, web storage and site sessions', () async {
    final p = env.db.pluginDataDao;
    await p.writeStorage('wuxiaworld', {'a': '{"value":1}', 'b': '{"value":2}'});
    await p.writeStorage('wuxiaworld', {'a': null, 'c': '{"value":3}'});
    expect(await p.readStorage('wuxiaworld'), {'b': '{"value":2}', 'c': '{"value":3}'});

    await p.saveWebStorage('wuxiaworld', local: {'oidc.user:x': '{"access_token":"t"}'});
    expect((await p.readWebStorage('wuxiaworld')).local, {'oidc.user:x': '{"access_token":"t"}'});

    await p.saveSession(pluginId: 'wuxiaworld', host: 'api2.wuxiaworld.com', header: 'Authorization', value: 'Bearer a');
    await p.saveSession(pluginId: 'wuxiaworld', host: 'api2.wuxiaworld.com', header: 'authorization', value: 'Bearer b');
    final sessions = await p.sessionsOf('wuxiaworld');
    expect(sessions.map((s) => (s.header, s.value)), [('authorization', 'Bearer b')]);
  });

  test('cleanup removes stale browse-only novels and stale chapter caches, keeps the rest', () async {
    final lib = env.db.libraryDao;
    final browseOnly = await lib.upsertNovel(novelInput('/browse'));
    final withHistory = await lib.upsertNovel(novelInput('/history'));
    final inLibrary = await lib.upsertNovel(novelInput('/library'));
    final recent = await lib.upsertNovel(novelInput('/recent'));
    for (final id in [browseOnly, withHistory, inLibrary, recent]) {
      await lib.replaceChapters(id, chapters(3, prefix: '/$id'));
    }
    await lib.setInLibrary(inLibrary, true);
    await lib.savePosition(withHistory, '/$withHistory/0', anchor);
    env.advance(const Duration(days: 31));
    await lib.upsertNovel(novelInput('/recent')); // touched recently

    final result = await env.db.maintenanceDao.cleanUp();
    expect(await lib.novelById(browseOnly), isNull);
    expect(await lib.novelById(withHistory), isNotNull, reason: 'has reading state');
    expect((await lib.watchChapters(withHistory).first), isEmpty, reason: 'stale chapter cache dropped');
    expect((await lib.watchChapters(inLibrary).first), hasLength(3));
    expect((await lib.watchChapters(recent).first), hasLength(3));
    expect(result, (novelsDeleted: 1, chapterListsDropped: 3));
  });
}
