// End to end: a plugin running in PluginHost, using AppHostServices for HTTP,
// session mirroring and storage, against a local server.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:plugin_services/plugin_services.dart';
import 'package:storage/storage.dart';

import 'support/test_server.dart';

void main() {
  test('plugin requests carry cookies and session headers; storage persists', () async {
    final server = await TestServer.start();
    final db = AppDatabase.memory();
    final sessions = SessionStore(db.pluginDataDao);
    final site = server.url('/');
    final services = AppHostServices(
      db: db,
      sessions: sessions,
      siteOf: (_) => site,
      http: PluginHttpClient(cookies: MemoryCookieStore(), userAgent: () => 'YxReader-Test/1.0'),
      storageFlushDelay: const Duration(milliseconds: 20),
    );
    final host = await PluginHost.start(services: services);
    addTearDown(() async {
      await host.dispose();
      await services.dispose();
      await db.close();
      await server.close();
    });

    server.routes['/home'] = (r) async => r.response.cookies.add(Cookie('cf_clearance', 'ok')..path = '/');
    server.routes['/api/chapter'] = (r) async {
      final authed = r.headers.value('authorization') == 'Bearer captured';
      r.response.write(authed ? '<p>locked chapter text</p>' : '<p>log in to read</p>');
    };
    await sessions.capture(
        pluginId: 'demo', siteUrl: site, requestUrl: Uri.parse(server.url('/api/x')), header: 'Authorization', value: 'Bearer captured');

    await host.load(PluginSource(id: 'demo', code: '''
      const { fetchApi } = require('@libs/fetch');
      const { storage } = require('@libs/storage');
      exports.default = {
        id: 'demo', name: 'Demo', site: '$site', version: '1.0.0',
        popularNovels: async () => [], searchNovels: async () => [],
        parseNovel: async (path) => ({ path, name: 'n', chapters: [] }),
        parseChapter: async (path) => {
          await fetchApi('$site' + 'home');
          const html = await (await fetchApi('$site' + 'api/chapter')).text();
          storage.set('lastChapter', path);
          return html;
        },
      };'''));

    expect(await host.parseChapter('demo', '/c/1'), '<p>locked chapter text</p>');
    final apiRequest = server.requests.last;
    expect(apiRequest.headers['cookie'], 'cf_clearance=ok');
    expect(apiRequest.headers['user-agent'], 'YxReader-Test/1.0');

    await Future<void>.delayed(const Duration(milliseconds: 100));
    await services.flush();
    final stored = await db.pluginDataDao.readStorage('demo');
    expect(jsonDecode(stored['lastChapter']!), containsPair('value', '/c/1'));
  });
}
