import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:yx_reader/library/uninstalled_search.dart';
import 'package:yx_reader/sources/blocked_sources.dart';
import 'package:yx_reader/sources/plugin_manager.dart';
import 'package:yx_reader/sources/source_preview_screen.dart';

AvailablePlugin plugin(String id, {String lang = 'English', String? name}) =>
    AvailablePlugin.fromJson({'id': id, 'name': name ?? id, 'lang': lang, 'version': '1', 'url': 'https://x/$id.js', 'site': 'https://$id.example'}, 'https://repo/plugins.min.json');

void main() {
  group('uninstalled search', () {
    test('runs a sliding window: never more than the cap at once, the next starts as one finishes', () async {
      var running = 0, peak = 0;
      final gates = <String, Completer<void>>{};
      final search = UninstalledSearch(
        concurrency: 3,
        search: (p, term) async {
          running++;
          if (running > peak) peak = running;
          await (gates[p.id] = Completer<void>()).future;
          running--;
          return [NovelItem(name: '$term in ${p.id}', path: '/${p.id}')];
        },
      );
      final run = search.run('dragon', [for (var i = 0; i < 7; i++) plugin('s$i')]);
      await Future<void>.delayed(Duration.zero);
      expect(gates.keys, ['s0', 's1', 's2'], reason: 'three started, the rest wait');
      gates['s1']!.complete(); // one finishes; the next starts at once, without waiting for s0 and s2
      await Future<void>.delayed(Duration.zero);
      expect(gates.keys, ['s0', 's1', 's2', 's3']);
      for (var i = 0; i < 7; i++) {
        while (!gates.containsKey('s$i')) {
          await Future<void>.delayed(Duration.zero);
        }
        if (!gates['s$i']!.isCompleted) gates['s$i']!.complete();
      }
      await run;
      expect(peak, 3);
      expect(search.running, isFalse);
      expect(search.finished, 7);
      expect(search.withResults.length, 7);
    });

    test('failures are counted and reported; empty sources are not listed', () async {
      final errors = <String>[];
      final search = UninstalledSearch(
        search: (p, term) async {
          if (p.id == 'bad') throw StateError('down');
          return p.id == 'empty' ? const [] : [NovelItem(name: 'n', path: '/n')];
        },
        onError: (p, t, e, st) => errors.add('${p.id}:$t'),
      );
      await search.run('x', [plugin('ok'), plugin('bad'), plugin('empty')]);
      expect(search.finished, 3);
      expect(search.failedCount, 1);
      expect(search.withResults.map((r) => r.plugin.id), ['ok']);
      expect(errors, ['bad:x']);
    });

    test('a failed source lists its error and can be retried on its own', () async {
      var calls = 0;
      final search = UninstalledSearch(
        search: (p, term) async {
          calls++;
          if (p.id == 'flaky' && calls <= 2) throw StateError('site down');
          return [NovelItem(name: 'n', path: '/n')];
        },
      );
      await search.run('x', [plugin('flaky'), plugin('fine')]);
      expect(search.failed.map((r) => r.plugin.id), ['flaky']);
      expect('${search.failed.single.error}', contains('site down'));
      await search.retry(search.failed.single);
      expect(search.failed, isEmpty);
      expect(search.withResults.map((r) => r.plugin.id).toSet(), {'flaky', 'fine'});
    });

    test('cancel skips the sources that have not started and ignores those still searching', () async {
      final gate = Completer<void>();
      final started = <String>[];
      final search = UninstalledSearch(
        concurrency: 2,
        search: (p, term) async {
          started.add(p.id);
          await gate.future;
          return [NovelItem(name: 'n', path: '/n')];
        },
      );
      final run = search.run('x', [for (var i = 0; i < 5; i++) plugin('s$i')]);
      await Future<void>.delayed(Duration.zero);
      search.cancel();
      gate.complete();
      await run;
      expect(started, ['s0', 's1']);
      expect(search.running, isFalse);
      expect(search.skippedCount, 5, reason: 'those running when cancelled are dropped too');
      expect(search.withResults, isEmpty);
    });
  });

  group('available sources', () {
    final all = [plugin('b', name: 'Bravo'), plugin('a', name: 'alpha'), plugin('c', name: 'Charlie'), plugin('d', lang: 'Spanish', name: 'Delta')];

    test('blocked sources go last, by name; the rest by name ignoring case', () {
      expect(orderAvailable(all, {'a'}).map((p) => p.id), ['b', 'c', 'd', 'a']);
      expect(orderAvailable(all, {}).map((p) => p.id), ['a', 'b', 'c', 'd']);
    });

    test('languages most common first', () {
      expect(languagesOf(all), ['English', 'Spanish']);
    });

    test('searchable: chosen language, not installed, not blocked, once per id', () {
      final dup = [...all, plugin('b', name: 'Bravo again')];
      expect(searchableUninstalled(dup, lang: 'English', installedIds: {'c'}, blocked: {'a'}).map((p) => p.id), ['b']);
    });

    test('blocked list parses leniently', () {
      expect(parseBlocked(['a', 3, 'b']), {'a', 'b'});
      expect(parseBlocked(null), isEmpty);
    });
  });

  test('chapter count of a paged list: first pages are assumed as full as the first', () {
    expect(estimateChapterCount(firstPage: 100, totalPages: 1), 100);
    expect(estimateChapterCount(firstPage: 100, totalPages: 5, lastPage: 37), 437);
    expect(estimateChapterCount(firstPage: 100, totalPages: 5), 100, reason: 'last page unknown: what we know');
  });
}
