// A paged chapter list is fetched a few pages at a time, so one refresh
// doesn't fill a site's connections. Uses a local server, so no widgets.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';

void main() {
  test('paged chapter lists: at most 3 page requests at once, all pages fetched', () async {
    var active = 0, peak = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((r) async {
      active++;
      peak = active > peak ? active : peak;
      await r.drain<void>();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      r.response.write(r.uri.path.substring(1)); // the page number
      await r.response.close();
      active--;
    });
    final code = '''
exports.default = {
  id: 'paged', name: 'Paged', site: 'http://127.0.0.1:${server.port}/', version: '1.0.0',
  popularNovels: async () => [], searchNovels: async () => [],
  parseNovel: async (path) => ({ path, name: 'N', totalPages: 8, chapters: [{ name: 'Chapter 1', path: '/p1/c1' }] }),
  parsePage: async (path, page) => {
    const n = await (await fetch('http://127.0.0.1:${server.port}/' + page)).text();
    return { chapters: [{ name: 'Chapter on page ' + n, path: '/p' + n + '/c1' }] };
  },
  parseChapter: async () => '<p>text</p>',
};''';
    final dir = await Directory.systemTemp.createTemp('yx_paged');
    final s = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
    addTearDown(() async {
      await server.close(force: true);
      await s.dispose();
      await dir.delete(recursive: true);
    });
    await s.db.sourcesDao.savePlugin(pluginId: 'paged', name: 'Paged', version: '1.0.0', code: code);

    final id = (await s.novels.refreshAndCount('paged', '/n')).id;
    final list = await s.db.libraryDao.watchChapters(id).first;
    expect(list, hasLength(8), reason: 'page 1 plus pages 2 to 8');
    expect(peak, lessThanOrEqualTo(3), reason: 'never more than 3 page requests at once');
    expect(peak, greaterThan(1), reason: 'but still several at a time');
  });
}
