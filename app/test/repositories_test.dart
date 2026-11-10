import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';

void main() {
  late AppServices services;
  late Directory dir;
  late HttpServer server;

  Future<void> start() async {
    dir = await Directory.systemTemp.createTemp('yx_repo_test');
    services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((r) async {
      await r.drain<void>();
      r.response.write(switch (r.uri.path) {
        '/plugins.min.json' => jsonEncode([
          {'id': 'a', 'name': 'A', 'site': 'https://a/', 'lang': 'English', 'version': '1.0.0', 'url': 'https://a/a.js'},
          {'id': 'broken'}, // missing fields: skipped
        ]),
        '/page.html' => '<html>not a repository</html>',
        _ => '{"not": "a list"}',
      });
      await r.response.close();
    });
  }

  Future<void> stop() async {
    await server.close(force: true);
    await services.dispose();
    await dir.delete(recursive: true);
  }

  test('no repository is added by default; adding one checks it serves a plugin list', () async {
    await start();
    addTearDown(stop);
    expect(await services.db.sourcesDao.watchRepositories().first, isEmpty, reason: 'the app ships no repository');

    final base = 'http://127.0.0.1:${server.port}';
    await expectLater(services.plugins.addRepository('$base/page.html'), throwsA(isA<FormatException>()));
    await expectLater(services.plugins.addRepository('$base/object.json'), throwsA(isA<FormatException>()));
    expect(await services.db.sourcesDao.watchRepositories().first, isEmpty, reason: 'nothing added on failure');

    expect(await services.plugins.addRepository('$base/plugins.min.json'), 1);
    expect((await services.db.sourcesDao.watchRepositories().first).map((r) => r.url), ['$base/plugins.min.json']);
    expect((await services.plugins.availablePlugins()).map((p) => p.id), ['a']);
  });
}
