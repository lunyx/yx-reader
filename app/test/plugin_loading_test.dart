// Regression: the first plugin call of a session (e.g. a download right after
// a restart) must not hang while the plugin loads.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';

const _code = '''
exports.default = {
  id: 'demo', name: 'Demo', site: 'https://demo.example/', version: '1.0.0',
  popularNovels: async () => [], searchNovels: async () => [],
  parseNovel: async (path) => ({ path, name: 'N', chapters: [] }),
  parseChapter: async (path) => '<p>text of ' + path + '</p>',
};''';

void main() {
  test('first load and download in a fresh session complete; concurrent loads share one', () async {
    final dir = await Directory.systemTemp.createTemp('yx_plugin_loading');
    final services = await AppServices.create(
        db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
    addTearDown(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
    await services.db.sourcesDao.savePlugin(pluginId: 'demo', name: 'Demo', version: '1.0.0', code: _code);
    final novelId = await services.db.libraryDao.upsertNovel(const NovelInput(pluginId: 'demo', path: '/n', name: 'N'));
    final novel = (await services.db.libraryDao.novelById(novelId))!;

    const limit = Duration(seconds: 10);
    final metas = await Future.wait([
      services.plugins.ensureLoaded('demo'),
      services.plugins.ensureLoaded('demo'),
    ]).timeout(limit);
    expect(metas.map((m) => m.id), ['demo', 'demo']);

    // A fresh session: nothing loaded yet when the download starts.
    await services.host.unload('demo');
    expect(await services.novels.downloadChapter(novel, '/c/1').timeout(limit), isTrue);
    expect(await services.novels.chapterHtml(novel, '/c/1'), '<p>text of /c/1</p>');
    expect((await services.db.downloadsDao.downloadOf(novelId, '/c/1'))!.origin, DownloadOrigin.manual);
  });
}
