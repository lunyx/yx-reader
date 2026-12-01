import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_host/plugin_host.dart';

import 'support/fake_services.dart';

/// A plugin whose methods are given as JS object members.
PluginSource plugin(String members, {String id = 'demo', String preamble = ''}) => PluginSource(id: id, code: '''
$preamble
exports.default = {
  id: '$id', name: 'Demo', site: 'https://demo.example/', version: '1.2.0',
  popularNovels: async () => [], searchNovels: async () => [],
  parseNovel: async (path) => ({ path, name: 'N', chapters: [] }),
  parseChapter: async () => '<p>text</p>',
  $members
};''');

void main() {
  late FakeServices services;
  late PluginHost host;
  late List<PluginLogRecord> logs;

  Future<void> startHost([PluginHostConfig config = const PluginHostConfig()]) async {
    host = await PluginHost.start(services: services, config: config);
    logs = [];
    host.logs.listen(logs.add);
    addTearDown(host.dispose);
  }

  setUp(() async {
    services = FakeServices();
    await startHost();
  });

  group('load', () {
    test('returns typed metadata', () async {
      final meta = await host.load(plugin('''
        filters: { genre: { type: 'Picker', label: 'Genre', value: 'all', options: [{ label: 'All', value: 'all' }, { label: 'Action', value: 'action' }] },
                   tags: { type: 'XCheckbox', label: 'Tags', value: {}, options: [] },
                   bogus: { type: 'Slider', label: 'x', value: 1 } },
        pluginSettings: { lang: { type: 'Select', label: 'Language', value: 'en', options: [{ label: 'English', value: 'en' }] },
                          user: { label: 'User', value: '' } },
        imageRequestInit: { headers: { Referer: 'https://demo.example/' } },
        parsePage: async () => ({ chapters: [] }),'''));
      expect(meta.id, 'demo');
      expect(meta.version, '1.2.0');
      expect(meta.filters.keys, ['genre', 'tags']);
      expect((meta.filters['genre']! as PickerFilter).options.map((o) => o.value), ['all', 'action']);
      expect(meta.filters['tags'], isA<ExcludableCheckboxFilter>());
      expect(meta.settings['lang'], isA<SelectSetting>());
      expect(meta.settings['user'], isA<TextSetting>());
      expect(meta.imageRequestInit.headers, {'Referer': 'https://demo.example/'});
      expect(meta.hasParsePage, isTrue);
      expect(meta.hasResolveUrl, isFalse);
      await pumpEventQueue();
      expect(logs.map((l) => l.message), contains('ignoring unsupported filter "bogus"'));
    });

    test('rejects broken code and id mismatches', () async {
      await expectLater(host.load(const PluginSource(id: 'x', code: 'this is not js')), throwsA(isA<PluginLoadError>()));
      await expectLater(host.load(plugin('', id: 'other').withId('expected')),
          throwsA(isA<PluginLoadError>().having((e) => e.message, 'message', contains('expected'))));
      expect(host.metadata('expected'), isNull);
    });

    test('calls to unknown plugins fail with PluginNotLoaded', () async {
      await expectLater(host.parseChapter('nope', '/c'), throwsA(isA<PluginNotLoaded>()));
    });
  });

  group('results are validated', () {
    test('novel lists drop unusable items and normalise the rest', () async {
      await host.load(plugin('''popularNovels: async () => [
          { name: ' One ', path: '/n/1', cover: 'https://img/1.jpg' }, { name: 'No path' }, { path: '/n/3' }, 'junk']'''));
      final novels = await host.popularNovels('demo', 1);
      expect(novels.map((n) => (n.name, n.path, n.cover)), [('One', '/n/1', 'https://img/1.jpg'), ('/n/3', '/n/3', null)]);
      await pumpEventQueue();
      expect(logs.map((l) => l.message), contains('popularNovels: dropped 2 novels without a path'));
    });

    test('a non-list result is a PluginOutputError', () async {
      await host.load(plugin('searchNovels: async () => ({ oops: true }),'));
      await expectLater(host.searchNovels('demo', 'x', 1), throwsA(isA<PluginOutputError>()));
    });

    test('parseNovel maps genres, status, scanlators and pages like LNReader', () async {
      await host.load(plugin('''parseNovel: async (path) => ({
          name: 'Novel', cover: '', genres: 'Action, Fantasy ,', status: 'On Hiatus', totalPages: '3',
          chapters: [{ name: 'Ch 1', path: '/c/1', chapterNumber: 1, releaseTime: '2026-01-02', scanlator: ['A', 'B'], page: 1 },
                     { name: 'broken' }] }),'''));
      final n = await host.parseNovel('demo', '/n/1');
      expect(n.path, '/n/1', reason: 'falls back to the requested path');
      expect(n.cover, isNull);
      expect(n.genres, ['Action', 'Fantasy']);
      expect(n.status, NovelStatus.onHiatus);
      expect(n.totalPages, 3);
      expect(n.chapters, hasLength(1));
      final c = n.chapters.single;
      expect((c.name, c.path, c.chapterNumber, c.releaseTime, c.scanlator, c.page), ('Ch 1', '/c/1', 1, '2026-01-02', 'A, B', '1'));
    });

    test('single-line fields are tidied: scraped newlines and padding collapse, no space before punctuation', () async {
      // AllNovelFull's author for Emperor's Domination, as scraped.
      await host.load(plugin(r'''parseNovel: async (path) => ({
          name: '  Emperor’s\n   Domination ', author: 'Yan Bi Xiao Sheng\n          ,\n        厌笔萧生',
          summary: 'Para one.\n\nPara two.',
          chapters: [{ name: 'Chapter 1 :\n  Start ( part 1 )', path: '/c/1' }] }),'''));
      final n = await host.parseNovel('demo', '/n/1');
      expect(n.name, 'Emperor’s Domination');
      expect(n.author, 'Yan Bi Xiao Sheng, 厌笔萧生');
      expect(n.summary, 'Para one.\n\nPara two.', reason: 'multi-line text keeps its paragraphs');
      expect(n.chapters.single.name, 'Chapter 1: Start (part 1)');
    });

    test('each call logs a summary of its result (for debug logs)', () async {
      await host.load(plugin('''parseNovel: async (path) => ({ name: 'Novel', status: 'Ongoing',
          chapters: [{ name: 'Ch 1', path: '/c/1' }, { name: 'Ch 2', path: '/c/2' }] }),'''));
      await host.parseNovel('demo', '/n/1');
      await host.parseChapter('demo', '/c/1');
      await Future<void>.delayed(Duration.zero);
      final results = logs.where((l) => l.level == 'result').map((l) => l.message).toList();
      expect(results[0], startsWith('parseNovel /n/1 → "Novel" · Ongoing · no author · 2 chapters in '));
      expect(results[0], endsWith('Sample (source order): #1 "Ch 1" /c/1 · #2 "Ch 2" /c/2'));
      expect(results[1], matches(RegExp(r'^parseChapter /c/1 → 11 chars in \d+ ms: "<p>text</p>"$')));
    });

    test('a novel without a name and a non-string chapter are output errors', () async {
      await host.load(plugin('parseNovel: async () => ({ chapters: [] }), parseChapter: async () => null,'));
      await expectLater(host.parseNovel('demo', '/n'), throwsA(isA<PluginOutputError>()));
      await expectLater(host.parseChapter('demo', '/c'), throwsA(isA<PluginOutputError>()));
    });

    test('parsePage requires the plugin to implement it', () async {
      await host.load(plugin(''));
      await expectLater(host.parsePage('demo', '/n', '2'), throwsA(isA<PluginOutputError>()));
      await host.load(plugin("parsePage: async (path, page) => ({ chapters: [{ name: 'p' + page, path: path + '/' + page }] }),"));
      expect((await host.parsePage('demo', '/n', '2')).chapters.single.path, '/n/2');
    });
  });

  group('filters', () {
    const filters = '''filters: { sort: { type: 'Picker', label: 'Sort', value: 'popular', options: [] },
                                  done: { type: 'Switch', label: 'Completed', value: false } },''';

    test('with no selection the plugin gets its own definitions (LNReader behaviour)', () async {
      await host.load(plugin('$filters popularNovels: async (page, opts) => [{ name: JSON.stringify(opts), path: "/x" }],'));
      final opts = jsonDecode((await host.popularNovels('demo', 1, showLatest: true)).single.name) as Map;
      expect(opts['showLatestNovels'], true);
      expect(opts['filters'], {
        'sort': {'type': 'Picker', 'label': 'Sort', 'value': 'popular', 'options': <Object?>[]},
        'done': {'type': 'Switch', 'label': 'Completed', 'value': false},
      });
    });

    test('selected values are merged into the definitions', () async {
      await host.load(plugin('$filters popularNovels: async (page, opts) => [{ name: JSON.stringify(opts.filters), path: "/x" }],'));
      final f = jsonDecode((await host.popularNovels('demo', 2, filters: {'done': true})).single.name) as Map;
      expect(f['done'], containsPair('value', true));
      expect(f['sort'], containsPair('value', 'popular'));
    });
  });

  test('resolveUrl follows LNReader rules', () async {
    await host.load(plugin(''));
    expect(await host.resolveUrl('demo', 'https://other.example/x'), 'https://other.example/x');
    expect(await host.resolveUrl('demo', 'novel/1'), 'https://demo.example/novel/1');
    await host.load(plugin("resolveUrl: (path, isNovel) => (isNovel ? 'https://n.example/' : 'https://c.example/') + path,"));
    expect(await host.resolveUrl('demo', 'a', isNovel: true), 'https://n.example/a');
    await host.load(plugin("resolveUrl: () => { throw new Error('boom'); },"));
    expect(await host.resolveUrl('demo', 'a'), 'a');
  });

  group('failures', () {
    test('plugin exceptions become PluginScriptError', () async {
      await host.load(plugin("parseChapter: async () => { throw new SyntaxError('layout changed'); },"));
      await expectLater(host.parseChapter('demo', '/c'), throwsA(isA<PluginScriptError>()
          .having((e) => e.jsName, 'jsName', 'SyntaxError')
          .having((e) => e.message, 'message', 'layout changed')));
    });

    test('network failures become PluginNetworkError; HTTP errors reach the plugin', () async {
      services.onText('https://demo.example/404', 'nope', status: 404);
      await host.load(plugin('''
        parseChapter: async (path) => { const r = await fetch('https://demo.example' + path); return r.status + ':' + await r.text(); },'''));
      expect(await host.parseChapter('demo', '/404'), '404:nope');
      await expectLater(host.parseChapter('demo', '/offline'), throwsA(isA<PluginNetworkError>()));
      expect(services.requests.first.$1, 'demo');
    });

    test('hung calls time out', () async {
      await startHost(const PluginHostConfig(callTimeout: Duration(milliseconds: 300)));
      await host.load(plugin('parseChapter: () => new Promise(() => {}),'));
      await expectLater(host.parseChapter('demo', '/c'), throwsA(isA<PluginTimeout>()));
    });

    test('runaway JS is interrupted, the runtime is recycled and works again', () async {
      await startHost(const PluginHostConfig(syncTimeout: Duration(milliseconds: 200)));
      await host.load(plugin('''
        parseChapter: async (p) => { if (p === '/spin') for (;;) {} globalThis.n = (globalThis.n || 0) + 1; return String(globalThis.n); },'''));
      expect(await host.parseChapter('demo', '/c'), '1');
      await expectLater(host.parseChapter('demo', '/spin'), throwsA(isA<PluginTimeout>()));
      expect(await host.parseChapter('demo', '/c'), '1', reason: 'fresh runtime after recycling');
    });

    test('running out of memory is PluginCrashed and storage survives the restart', () async {
      await startHost(const PluginHostConfig(memoryLimitBytes: 48 * 1024 * 1024));
      await host.load(plugin('''
        parseChapter: async (p) => {
          if (p === '/hog') { globalThis.hog = []; for (;;) globalThis.hog.push('x'.repeat(1e5) + Math.random()); }
          if (p === '/save') { storage.set('k', 'kept'); return 'saved'; }
          return String(storage.get('k'));
        },''', preamble: "const { storage } = require('@libs/storage');"));
      expect(await host.parseChapter('demo', '/save'), 'saved');
      await expectLater(host.parseChapter('demo', '/hog'), throwsA(isA<PluginCrashed>()));
      expect(await host.parseChapter('demo', '/read'), 'kept');
    });

    test('a call that runs out of memory once is retried on a fresh runtime', () async {
      await startHost(const PluginHostConfig(memoryLimitBytes: 48 * 1024 * 1024));
      var attempts = 0;
      services.routes['https://demo.example/attempt'] = (r) {
        attempts++;
        return BridgeResponse(status: 200, url: r.url, body: Uint8List.fromList(utf8.encode('$attempts')));
      };
      await host.load(plugin('''
        parseChapter: async () => {
          const n = await (await fetch('https://demo.example/attempt')).text();
          if (n === '1') { globalThis.hog = []; for (;;) globalThis.hog.push('x'.repeat(1e5) + Math.random()); }
          return 'ok on attempt ' + n;
        },'''));
      expect(await host.parseChapter('demo', '/c'), 'ok on attempt 2');
      expect(attempts, 2);
    });

    test('plugin JS runs off the calling isolate', () async {
      await host.load(plugin("parseChapter: async () => { const end = Date.now() + 600; while (Date.now() < end) {} return 'done'; },"));
      final ticks = <int>[];
      final timer = Timer.periodic(const Duration(milliseconds: 50), (t) => ticks.add(t.tick));
      expect(await host.parseChapter('demo', '/c'), 'done');
      timer.cancel();
      expect(ticks.length, greaterThan(5), reason: 'this isolate kept running while the plugin was busy');
    });
  });

  group('storage, settings and web storage', () {
    test('plugin writes are persisted; settings and snapshots reach the plugin', () async {
      services.storage['demo'] = {'seen': jsonEncode({'created': '2026-01-01T00:00:00Z', 'value': 3})};
      services.webStorage['demo'] = const WebStorageSnapshot(localStorage: {'token': 'abc'});
      await host.load(plugin('''
        parseChapter: async () => {
          storage.set('last', 'ch');
          return JSON.stringify([storage.get('seen'), storage.get('lang'), localStorage.get()]);
        },''', preamble: "const { storage, localStorage } = require('@libs/storage');"));
      expect(jsonDecode(await host.parseChapter('demo', '/c')), [3, null, {'token': 'abc'}]);
      await pumpEventQueue();
      expect(jsonDecode(services.storage['demo']!['last']!), containsPair('value', 'ch'));

      host.setSetting('demo', 'lang', 'fr');
      host.setWebStorage('demo', const WebStorageSnapshot(localStorage: {'token': 'new'}));
      expect(jsonDecode(await host.parseChapter('demo', '/c')), [3, 'fr', {'token': 'new'}]);
      expect(jsonDecode(services.storage['demo']!['lang']!), containsPair('value', 'fr'));
    });

    test('idle runtimes are evicted and restart with persisted state', () async {
      await startHost(const PluginHostConfig(idleTimeout: Duration(milliseconds: 200)));
      await host.load(plugin('''
        parseChapter: async () => { globalThis.calls = (globalThis.calls || 0) + 1; storage.set('total', (storage.get('total') || 0) + 1);
                                    return globalThis.calls + '/' + storage.get('total'); },''',
          preamble: "const { storage } = require('@libs/storage');"));
      expect(await host.parseChapter('demo', '/c'), '1/1');
      expect(await host.parseChapter('demo', '/c'), '2/2');
      await Future<void>.delayed(const Duration(milliseconds: 700));
      expect(await host.parseChapter('demo', '/c'), '1/3', reason: 'new runtime, storage kept');
    });

    test('console output is forwarded to logs', () async {
      await host.load(plugin("parseChapter: async () => { console.warn('slow site'); return ''; },"));
      await host.parseChapter('demo', '/c');
      await pumpEventQueue();
      expect(logs.where((l) => l.level == 'warn').map((l) => l.message), contains('slow site'));
    });
  });
}

extension on PluginSource {
  PluginSource withId(String id) => PluginSource(id: id, code: code);
}
