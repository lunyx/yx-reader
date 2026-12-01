import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_host/plugin_host.dart';

import 'support/fake_bridge.dart';

void main() {
  late FakeBridge bridge;
  late List<(String, String)> console;

  /// Starts a runtime, loads a test plugin whose `popularNovels(page, opts)`
  /// runs [js] as an async function body, and returns a caller for it.
  Future<(PluginRuntime, Future<Object?> Function())> withPlugin(String js,
      {PluginRuntimeContext? context, String preamble = ''}) async {
    final rt = PluginRuntime.start(
      bridge: bridge,
      context: context ?? const PluginRuntimeContext(pluginId: 'test.plugin'),
      onConsole: (l, m) => console.add((l, m)),
    );
    addTearDown(rt.dispose);
    await rt.load(pluginSource(body: '''
      $preamble
      var overrides = { popularNovels: async function (page, opts) { $js } };
    '''));
    return (rt, () => rt.call('popularNovels', [1, <String, Object?>{}]));
  }

  Future<Object?> run(String js, {PluginRuntimeContext? context, String preamble = ''}) async =>
      (await withPlugin(js, context: context, preamble: preamble)).$2();

  setUp(() {
    bridge = FakeBridge();
    console = [];
  });

  group('loading', () {
    test('returns metadata like LNReader exposes', () async {
      final rt = PluginRuntime.start(bridge: bridge, context: const PluginRuntimeContext(pluginId: 'p'));
      addTearDown(rt.dispose);
      final meta = await rt.load(pluginSource(id: 'demo', body: '''
        var overrides = { filters: { sort: { type: 'Picker', label: 'Sort', value: 'new', options: [] } },
          parsePage: async () => ({ chapters: [] }), webStorageUtilized: true };'''));
      expect(meta, containsPair('id', 'demo'));
      expect(meta, containsPair('version', '1.0.0'));
      expect(meta, containsPair('webStorageUtilized', true));
      expect((meta['filters']! as Map)['sort'], containsPair('type', 'Picker'));
      expect(meta['methods'], containsAll(['popularNovels', 'parsePage']));
      expect(meta['methods'], isNot(contains('resolveUrl')));
    });

    test('rejects code without a valid default export', () async {
      final rt = PluginRuntime.start(bridge: bridge, context: const PluginRuntimeContext(pluginId: 'p'));
      addTearDown(rt.dispose);
      await expectLater(rt.load('exports.default = { id: "x" };'),
          throwsA(isA<JsEngineException>().having((e) => e.message, 'message', contains('missing'))));
    });

    test('plugins see the LNReader module surface; unknown modules warn', () async {
      final r = await run('''
        const names = ['htmlparser2', 'cheerio', 'dayjs', 'urlencode', '@libs/novelStatus', '@libs/fetch',
          '@libs/isAbsoluteUrl', '@libs/filterInputs', '@libs/defaultCover', '@libs/aes', '@libs/utils', '@libs/storage', '@/types/constants'];
        return Object.fromEntries(names.map((n) => [n, typeof require(n)]).concat([['nope', typeof require('nope')]]));
      ''', preamble: 'var require0 = null;');
      expect(r, containsPair('cheerio', 'object'));
      expect(r, containsPair('dayjs', 'function'));
      expect(r, containsPair('@libs/storage', 'object'));
      expect(r, containsPair('@/types/constants', 'object'), reason: 'novelfire and novelphoenix require it');
      expect(r, containsPair('nope', 'undefined'));
      expect(console, contains(('warn', 'plugin requested unknown module "nope"')));
    });

    test('plugins cannot reach the raw host bridge', () async {
      expect(await run("return [typeof __yx_host, typeof Buffer];"), ['undefined', 'undefined'], reason: 'Buffer is bundled for urlencode but not exposed');
    });

    test('unknown or missing methods fail clearly', () async {
      final (rt, _) = await withPlugin('return [];');
      await expectLater(rt.call('deleteEverything', []), throwsA(isA<JsEngineException>()));
      await expectLater(rt.call('resolveUrl', ['x', true]),
          throwsA(isA<JsEngineException>().having((e) => e.message, 'm', contains('does not implement'))));
    });

    test('errors thrown by plugin code carry their message', () async {
      await expectLater(run('throw new Error("site layout changed");'),
          throwsA(isA<JsEngineException>().having((e) => e.message, 'message', 'site layout changed')));
    });
  });

  group('@libs/fetch', () {
    test('fetchApi merges LNReader default headers into plain-object headers', () async {
      bridge.onText('https://example.com/a', 'ok');
      await run('''
        const { fetchApi } = require('@libs/fetch');
        const r = await fetchApi('https://example.com/a', { headers: { Referer: 'https://example.com/', Accept: 'text/html' } });
        return await r.text();''');
      final h = bridge.requests.single.headers;
      expect(h['referer'], 'https://example.com/');
      expect(h['accept'], 'text/html', reason: 'plugin headers override defaults');
      expect(h['accept-language'], '*');
      expect(h['cache-control'], 'max-age=0');
      expect(h.containsKey('user-agent'), isFalse, reason: 'the host HTTP client applies the UA');
    });

    test('fetchApi leaves a Headers instance as is (LNReader behaviour)', () async {
      bridge.onText('https://example.com/a', 'ok');
      await run('''
        const { fetchApi } = require('@libs/fetch');
        await fetchApi('https://example.com/a', { headers: new Headers({ 'X-Test': '1' }) });''');
      expect(bridge.requests.single.headers, {'x-test': '1'});
    });

    test('fetchText returns text, and "" on HTTP errors or network failure', () async {
      bridge.onText('https://example.com/ok', 'héllo');
      bridge.onText('https://example.com/404', 'missing', status: 404);
      final r = await run('''
        const { fetchText } = require('@libs/fetch');
        return [await fetchText('https://example.com/ok'), await fetchText('https://example.com/404'),
                await fetchText('https://example.com/unreachable')];''');
      expect(r, ['héllo', '', '']);
    });

    test('fetchText with a non-UTF-8 encoding decodes via the host', () async {
      bridge.on('https://example.com/gbk', (r) => BridgeResponse(status: 200, url: r.url, body: Uint8List.fromList([0xc4, 0xe3])));
      expect(await run('''
        const { fetchText } = require('@libs/fetch');
        return await fetchText('https://example.com/gbk', undefined, 'gbk');'''), 'decoded-as-gbk:2');
    });

    test('fetchProto frames the request as gRPC-web and decodes the response', () async {
      // message Reply { string name = 1; int32 count = 2; }  => name "abc", count 5
      final message = [0x0a, 0x03, 0x61, 0x62, 0x63, 0x10, 0x05];
      bridge.on('https://api.example.com/Svc/Get', (r) => BridgeResponse(
          status: 200, url: r.url,
          body: Uint8List.fromList([0, 0, 0, 0, message.length, ...message, 0x80, 0, 0, 0, 0])));
      final r = await run('''
        const { fetchProto } = require('@libs/fetch');
        const proto = 'syntax = "proto3"; message Req { string slug = 1; } message Reply { string name = 1; int32 count = 2; }';
        const res = await fetchProto({ proto, requestType: 'Req', responseType: 'Reply', requestData: { slug: 'xy' } },
          'https://api.example.com/Svc/Get', { headers: { 'Content-Type': 'application/grpc-web+proto' } });
        return { name: res.name, count: res.count };''');
      expect(r, {'name': 'abc', 'count': 5});
      final req = bridge.requests.single;
      expect(req.method, 'POST');
      expect(req.headers['content-type'], 'application/grpc-web+proto');
      expect(req.body, [0, 0, 0, 0, 4, 0x0a, 0x02, 0x78, 0x79]);
    });
  });

  group('browser globals', () {
    test('fetch encodes string, URLSearchParams and FormData bodies like browsers', () async {
      for (final p in ['s', 'u', 'f']) {
        bridge.onText('https://example.com/$p', '{"ok":true}');
      }
      final r = await run('''
        await fetch('https://example.com/s', { method: 'POST', body: 'plain' });
        await fetch('https://example.com/u', { method: 'post', body: new URLSearchParams({ q: 'a b', page: '2' }) });
        const fd = new FormData(); fd.append('term', 'x y'); fd.append('file', new Blob(['hi'], { type: 'text/plain' }), 'a.txt');
        const res = await fetch('https://example.com/f', { method: 'POST', body: fd });
        return await res.json();''');
      expect(r, {'ok': true});
      final [s, u, f] = bridge.requests;
      expect(s.headers['content-type'], 'text/plain;charset=UTF-8');
      expect(utf8.decode(s.body!), 'plain');
      expect(u.method, 'POST');
      expect(u.headers['content-type'], startsWith('application/x-www-form-urlencoded'));
      expect(utf8.decode(u.body!), 'q=a+b&page=2');
      final boundary = f.headers['content-type']!.split('boundary=').last;
      final body = utf8.decode(f.body!);
      expect(body, contains('--$boundary\r\nContent-Disposition: form-data; name="term"\r\n\r\nx y\r\n'));
      expect(body, contains('name="file"; filename="a.txt"\r\nContent-Type: text/plain\r\n\r\nhi\r\n'));
      expect(body, endsWith('--$boundary--\r\n'));
    });

    test('GET with a body is rejected, as in browsers', () async {
      await expectLater(run("await fetch('https://example.com/', { body: 'x' });"),
          throwsA(isA<JsEngineException>().having((e) => e.name, 'name', 'TypeError')));
    });

    test('Response exposes status, headers, body readers and single-use bodies', () async {
      bridge.onText('https://example.com/r', '{"a":1}', status: 201, headers: {'content-type': 'application/json'});
      final r = await run('''
        const res = await fetch('https://example.com/r');
        const copy = res.clone();
        const json = await res.json();
        let reused = false; try { await res.text(); } catch (e) { reused = e instanceof TypeError; }
        return { status: res.status, ok: res.ok, type: res.headers.get('Content-Type'), json,
                 bytes: new Uint8Array(await copy.arrayBuffer()).length, reused };''');
      expect(r, {'status': 201, 'ok': true, 'type': 'application/json', 'json': {'a': 1}, 'bytes': 7, 'reused': true});
    });

    test('Headers are case-insensitive and append combines values', () async {
      expect(await run('''
        const h = new Headers({ 'X-A': '1' }); h.append('x-a', '2'); h.set('B', '3');
        return [h.get('x-A'), h.has('b'), [...h.keys()]];'''), ['1, 2', true, ['b', 'x-a']]);
    });

    test('atob/btoa, FileReader, setTimeout and URL work', () async {
      expect(await run('''
        const fr = new FileReader();
        const dataUrl = await new Promise((res) => { fr.onload = () => res(fr.result); fr.readAsDataURL(new Blob(['hi'])); });
        await new Promise((r) => setTimeout(r, 5));
        return [btoa('hello'), atob('aGVsbG8='), dataUrl, new URL('/x?y=1', 'https://a.com/b').href];'''),
          ['aGVsbG8=', 'hello', 'data:application/octet-stream;base64,aGk=', 'https://a.com/x?y=1']);
    });
  });

  group('@libs/storage', () {
    test('set/get/raw/getAllKeys/delete/clearAll, persisted write-behind', () async {
      final r = await run('''
        const { storage } = require('@libs/storage');
        storage.set('token', { v: 1 });
        storage.set('tmp', 'x', Date.now() + 60000);
        const out = { token: storage.get('token'), raw: storage.get('tmp', true).value, keys: storage.getAllKeys() };
        storage.delete('token');
        out.afterDelete = storage.get('token') ?? null;
        storage.clearAll();
        out.afterClear = storage.getAllKeys();
        return out;''');
      expect(r, {'token': {'v': 1}, 'raw': 'x', 'keys': ['token', 'tmp'], 'afterDelete': null, 'afterClear': []});
      await pumpEventQueue();
      expect(bridge.storageOps.map((o) => '${o.$1}:${o.$2}'),
          ['set:token', 'set:tmp', 'delete:token', 'delete:tmp']);
      expect(jsonDecode(bridge.storageOps.first.$3!), containsPair('value', {'v': 1}));
    });

    test('starts from the persisted snapshot; expired items vanish', () async {
      final past = DateTime.now().subtract(const Duration(minutes: 1)).millisecondsSinceEpoch;
      final r = await run('''
        const { storage } = require('@libs/storage');
        return [storage.get('kept'), storage.get('old'), storage.getAllKeys()];''',
          context: PluginRuntimeContext(pluginId: 'p', storage: {
            'kept': jsonEncode({'created': '2026-01-01T00:00:00Z', 'value': 'yes'}),
            'old': jsonEncode({'created': '2026-01-01T00:00:00Z', 'value': 'no', 'expires': past}),
          }));
      expect(r, ['yes', null, ['kept']]);
    });

    test('host-side updates and web storage are visible to the plugin', () async {
      final (rt, call) = await withPlugin('''
        const { storage, localStorage, sessionStorage } = require('@libs/storage');
        return [storage.get('setting'), localStorage.get(), sessionStorage.get()];''',
          context: const PluginRuntimeContext(pluginId: 'p', localStorage: {'a': '1'}));
      expect(await call(), [null, {'a': '1'}, null]);
      rt.updateStorage('setting', jsonEncode({'created': '2026-01-01T00:00:00Z', 'value': true}));
      rt.setWebStorage(localStorage: {'token': 't'}, sessionStorage: {'s': '2'});
      expect(await call(), [true, {'token': 't'}, {'s': '2'}]);
    });
  });

  group('static @libs', () {
    test('constants and helpers match LNReader', () async {
      final r = await run('''
        const { NovelStatus } = require('@libs/novelStatus');
        const { FilterTypes } = require('@libs/filterInputs');
        const { isUrlAbsolute } = require('@libs/isAbsoluteUrl');
        const { defaultCover } = require('@libs/defaultCover');
        const { encode, decode } = require('urlencode');
        return { onHiatus: NovelStatus.OnHiatus, xcb: FilterTypes.ExcludableCheckboxGroup,
          abs: ['https://a.com/x', '//a.com', '/x', 'a.com'].map(isUrlAbsolute),
          cover: defaultCover.includes('coverNotAvailable'), enc: encode('a b/é'), dec: decode('%C3%A9'),
          gbk: encode('中文', 'gbk'), gbkBack: decode('%D6%D0%CE%C4', 'gbk') };''');
      expect(r, {'onHiatus': 'On Hiatus', 'xcb': 'XCheckbox', 'abs': [true, true, false, false],
          'cover': true, 'enc': 'a%20b%2F%C3%A9', 'dec': 'é', 'gbk': '%D6%D0%CE%C4', 'gbkBack': '中文'});
    });

    test('cheerio, dayjs and AES-GCM work', () async {
      final r = await run('''
        const { load } = require('cheerio');
        const dayjs = require('dayjs');
        const { gcm } = require('@libs/aes');
        const { utf8ToBytes, bytesToUtf8 } = require('@libs/utils');
        const \$ = load('<ul><li class="n"><a href="/novel/1">One</a></li><li class="n"><a href="/novel/2">Two</a></li></ul>');
        const key = new Uint8Array(32).fill(7), nonce = new Uint8Array(12).fill(1);
        const sealed = gcm(key, nonce).encrypt(utf8ToBytes('secret'));
        return { links: \$('li.n a').map((i, el) => \$(el).attr('href')).get(),
          date: dayjs('2026-11-09').add(1, 'day').format('YYYY-MM-DD'),
          aes: bytesToUtf8(gcm(key, nonce).decrypt(sealed)) };''');
      expect(r, {'links': ['/novel/1', '/novel/2'], 'date': '2026-11-10', 'aes': 'secret'});
    });
  });
}
