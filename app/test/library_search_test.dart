import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/app.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/core/blocked_notes.dart';
import 'package:yx_reader/core/widgets.dart' show BottomInset, ErrorRetry, describeError;
import 'package:yx_reader/sources/plugin_manager.dart' show PluginDownloadError, SourceNotInstalled;
import 'package:yx_reader/library/global_search.dart';
import 'package:yx_reader/library/library_screen.dart';
import 'package:yx_reader/novel/novel_screen.dart';
import 'package:yx_reader/settings/app_settings.dart';
import 'package:yx_reader/sources/browse_source_screen.dart' show NovelTile, SliverNovelGrid;

NovelRow novel(String name, {String? custom, String? author, String? artist}) => NovelRow(
    id: name, pluginId: 'p', path: '/$name', name: name, customName: custom, author: author, artist: artist, status: 'Ongoing',
    genres: const [], inLibrary: true, createdAt: DateTime(2026), updatedAt: DateTime(2026));

LibraryNovel lib(NovelRow n, {int unread = 0, int total = 0, DateTime? read, DateTime? found}) =>
    LibraryNovel(n, unread: unread, downloaded: 0, total: total, lastReadAt: read, lastFoundAt: found);

InstalledPluginRow plugin(String id, String name) => InstalledPluginRow(
    pluginId: id, name: name, version: '1', code: '', installedAt: DateTime(2026), updatedAt: DateTime(2026));

String _plugin(String id, String search) => '''
exports.default = {
  id: '$id', name: '$id', site: 'https://$id.example/', version: '1.0.0',
  popularNovels: async () => [],
  searchNovels: async (term) => $search,
  parseNovel: async (path) => ({ path, name: 'Novel at ' + path, chapters: [] }),
  parseChapter: async () => '<p>text</p>',
};''';

void _noop() {}

void main() {
  test('a failed plugin download is explained as the repository, not the source site', () {
    final text = describeError(const PluginDownloadError('Arcane', 'raw.githubusercontent.com', 'Failed host lookup'));
    expect(text, contains('plugin from its repository (raw.githubusercontent.com)'));
    expect(text, contains("source's own site wasn't contacted"));
    expect(text, contains('Failed host lookup'));
  });

  test('a source that is not installed is explained, not shown as a raw error', () {
    expect(describeError(const SourceNotInstalled('gone')), "This novel's source (gone) isn't installed.");
  });

  testWidgets('a failed source is readable on a small screen: the text has the full width, the actions sit below', (tester) async {
    tester.view.physicalSize = const Size(360 * 2, 800 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    var hid = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: FailedSourceTile(
          name: 'Archive Of Our Own (not installed)',
          error: StateError('x'),
          onOpenSite: () {},
          onRetry: () {},
          onHide: () => hid = true,
        ),
      ),
    ));
    final name = tester.getSize(find.text('Archive Of Our Own (not installed)'));
    expect(name.width, greaterThan(250), reason: 'not squeezed by buttons beside it');
    expect(name.height, lessThan(50), reason: 'at most two lines (the test font is wide), not wrapped word by word');
    final buttons = tester.getTopLeft(find.text('Retry')).dy;
    expect(buttons, greaterThan(tester.getBottomLeft(find.text('Archive Of Our Own (not installed)')).dy), reason: 'actions below the text');
    await tester.tap(find.text('Hide'));
    expect(hid, isTrue);
    final error = tester.widget<Text>(find.textContaining('Bad state'));
    expect(error.maxLines, isNull, reason: 'the error is shown in full, not cut off');
    expect(error.overflow, isNot(TextOverflow.ellipsis));
  });

  test('blocked notes: a source blocked with the solver unreachable is explained for a few minutes only', () {
    var now = DateTime(2026, 11, 10, 12);
    final notes = BlockedNotes(now: () => now);
    expect(notes.hintFor('p'), isNull);
    notes.add('p');
    notes.add(null);
    expect(notes.hintFor('p'), BlockedNotes.hint);
    expect(notes.hintFor('other'), isNull);
    expect(notes.hintFor(null), isNull);
    now = now.add(const Duration(minutes: 6));
    expect(notes.hintFor('p'), isNull, reason: 'a later, different failure is not blamed on it');
  });

  testWidgets('failed rows and error screens show the hint under the error', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          FailedSourceTile(name: 'Arcane', error: StateError('x'), onOpenSite: () {}, onRetry: () {}, hint: BlockedNotes.hint),
          const SizedBox(height: 300, child: ErrorRetry(error: 'boom', onRetry: _noop, hint: BlockedNotes.hint)),
        ]),
      ),
    ));
    expect(find.text(BlockedNotes.hint), findsNWidgets(2));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: FailedSourceTile(name: 'Arcane', error: StateError('x'), onOpenSite: () {}, onRetry: () {}))));
    expect(find.text(BlockedNotes.hint), findsNothing, reason: 'no hint unless it applies');
  });

  testWidgets('the end of a scrolling screen clears the navigation bar (edge to edge)', (tester) async {
    const bar = 48.0; // logical px
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(400 * 2, 800 * 2);
    tester.view.padding = const FakeViewPadding(bottom: bar * 2);
    tester.view.viewPadding = const FakeViewPadding(bottom: bar * 2);
    addTearDown(tester.view.reset);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;

    // A grid (library, browse) ends above the bar...
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        home: Scaffold(body: LibraryGrid(novels: [for (var i = 0; i < 40; i++) lib(novel('N$i'))])),
      ),
    ));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -20000));
    await tester.pumpAndSettle();
    final last = tester.getRect(find.text('N39'));
    expect(last.bottom, lessThanOrEqualTo(screen.height - bar), reason: 'the last title is not under the navigation bar');

    // ...and so does a list with its own padding (global search, preview).
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(padding: const EdgeInsets.all(16), children: [
          for (var i = 0; i < 40; i++) Text('Row $i'),
          const BottomInset(),
        ]),
      ),
    ));
    await tester.drag(find.byType(ListView), const Offset(0, -20000));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('Row 39')).bottom, lessThanOrEqualTo(screen.height - bar));
  });

  testWidgets('library covers: novels whose source is not installed are marked', (tester) async {
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        home: Scaffold(
          body: LibraryGrid(
            novels: [lib(novel('Orphan').copyWith(pluginId: 'gone')), lib(novel('Fine'))],
            missingSources: const {'gone'},
          ),
        ),
      ),
    ));
    await tester.pump();
    expect(find.byIcon(Icons.link_off), findsOneWidget, reason: 'only the novel from the missing source');
  });

  test('library sorting: by title, last read, newest chapter; never-read ones last in either direction', () {
    final a = lib(novel('Alpha'), read: DateTime(2026, 1, 1), found: DateTime(2026, 3, 1), unread: 5, total: 10);
    final b = lib(novel('beta'), read: DateTime(2026, 2, 1), unread: 1, total: 99);
    final c = lib(novel('Gamma'), found: DateTime(2026, 2, 1), unread: 9, total: 50);
    List<String> order(LibrarySortKey k, bool asc) => sortLibrary([c, a, b], LibrarySort(key: k, ascending: asc)).map((l) => l.novel.name).toList();
    expect(order(LibrarySortKey.title, true), ['Alpha', 'beta', 'Gamma']);
    expect(order(LibrarySortKey.title, false), ['Gamma', 'beta', 'Alpha']);
    expect(order(LibrarySortKey.lastRead, false), ['beta', 'Alpha', 'Gamma']);
    expect(order(LibrarySortKey.lastRead, true), ['Alpha', 'beta', 'Gamma'], reason: 'never read is last either way');
    expect(order(LibrarySortKey.newestChapter, false), ['Alpha', 'Gamma', 'beta']);
    expect(order(LibrarySortKey.unread, false), ['Gamma', 'Alpha', 'beta']);
    expect(order(LibrarySortKey.chapters, false), ['beta', 'Gamma', 'Alpha']);
  });

  test('sort setting round-trips and falls back to title ascending', () {
    expect(LibrarySort.fromJson(const LibrarySort(key: LibrarySortKey.lastRead, ascending: false).toJson()).key, LibrarySortKey.lastRead);
    final d = LibrarySort.fromJson(null);
    expect((d.key, d.ascending), (LibrarySortKey.title, true));
  });

  test('a failing source is reported to the error callback', () async {
    final errors = <String>[];
    final search = GlobalSearch(
      search: (id, term) async => throw StateError('boom $id'),
      onError: (p, term, e, st) => errors.add('${p.pluginId}:$term:$e'),
    );
    await search.run('dragon', [plugin('x', 'X')]);
    expect(errors.single, contains('x:dragon:'));
    expect(errors.single, contains('boom x'));
  });

  testWidgets('tiles in a row: same cover size whatever the title length, rows as tall as the longest title', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: CustomScrollView(slivers: [
          SliverNovelGrid(
            columns: 3,
            itemCount: 3,
            itemBuilder: (_, i) => NovelTile(
              title: i == 0 ? 'Short' : 'A very long title that needs several lines to show in full ' * 2,
              cover: Container(key: ValueKey('cover$i'), color: Colors.red),
              onTap: () {},
            ),
          ),
        ]),
      ),
    ));
    final c0 = tester.getSize(find.byKey(const ValueKey('cover0')));
    final c1 = tester.getSize(find.byKey(const ValueKey('cover1')));
    final c2 = tester.getSize(find.byKey(const ValueKey('cover2')));
    expect(c1, c0);
    expect(c2, c0);
    expect(c0.height / c0.width, closeTo(1.5, 0.01));
    expect(tester.getTopLeft(find.byKey(const ValueKey('cover1'))).dy, tester.getTopLeft(find.byKey(const ValueKey('cover0'))).dy);
  });

  test('library search matches title, custom title, author and artist, ignoring case and spacing', () {
    final all = [
      lib(novel("Emperor's Domination", author: 'Yan Bi Xiao Sheng')),
      lib(novel('Chaotic Sword God', custom: 'CSG', artist: 'Some Artist')),
      lib(novel('Shen Yin Wang Zuo')),
    ];
    List<String> names(String q) => filterLibrary(all, q).map((l) => l.novel.name).toList();
    expect(names(''), hasLength(3));
    expect(names('  emperor '), ["Emperor's Domination"]);
    expect(names('XIAO'), ["Emperor's Domination"], reason: 'author');
    expect(names('csg'), ['Chaotic Sword God'], reason: 'custom title');
    expect(names('artist'), ['Chaotic Sword God']);
    expect(names('god'), ['Chaotic Sword God']);
    expect(names('zzz'), isEmpty);
  });

  group('GlobalSearch', () {
    test('sources answer on their own: one failing or slow does not hold up the others; retry works', () async {
      final slow = Completer<List<NovelItem>>();
      var bAttempts = 0;
      final search = GlobalSearch(search: (id, term) async {
        if (id == 'a') return [NovelItem(name: 'A $term', path: '/a')];
        if (id == 'b') {
          if (++bAttempts == 1) throw StateError('site down');
          return [const NovelItem(name: 'B result', path: '/b')];
        }
        return slow.future;
      });
      addTearDown(search.dispose);
      final run = search.run('  term ', [plugin('a', 'A'), plugin('b', 'B'), plugin('c', 'C')]);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final byId = {for (final s in search.sources) s.plugin.pluginId: s};
      expect(search.query, 'term');
      expect(byId['a']!.state, SourceSearchState.done);
      expect(byId['a']!.novels.single.name, 'A term');
      expect(byId['b']!.state, SourceSearchState.failed);
      expect(byId['c']!.state, SourceSearchState.loading, reason: 'still waiting, the rest is already shown');
      expect(search.searching, isTrue);

      await search.retry(byId['b']!);
      expect(byId['b']!.state, SourceSearchState.done);
      slow.complete(const []);
      await run;
      expect(search.searching, isFalse);
    });

    test('a newer search replaces an older one; late answers from the old one are ignored', () async {
      final first = Completer<List<NovelItem>>();
      var calls = 0;
      final search = GlobalSearch(search: (id, term) async => ++calls == 1 ? first.future : [NovelItem(name: 'new $term', path: '/n')]);
      addTearDown(search.dispose);
      final oldRun = search.run('old', [plugin('a', 'A')]);
      await search.run('new', [plugin('a', 'A')]);
      first.complete([const NovelItem(name: 'stale', path: '/s')]);
      await oldRun;
      expect(search.sources.single.novels.single.name, 'new new');
      expect(search.query, 'new');
    });
  });

  testWidgets('library search, then all sources: results per source, in-library marked, failures and empty sources listed', (tester) async {
    late AppServices services;
    late Directory dir;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_search_test');
      services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      final sources = {
        'srcA': "[{ name: 'Emperor Rising ' + term, path: '/e', cover: '' }, { name: 'Another ' + term, path: '/a' }]",
        'srcB': "(() => { throw new Error('site down'); })()",
        'srcC': '[]',
      };
      for (final MapEntry(key: id, value: search) in sources.entries) {
        await services.db.sourcesDao.savePlugin(pluginId: id, name: 'Source ${id.substring(3)}', version: '1.0.0', code: _plugin(id, search));
      }
      for (final n in ["Emperor's Domination", 'Chaotic Sword God']) {
        final id = await services.db.libraryDao.upsertNovel(NovelInput(pluginId: 'srcA', path: n == 'Chaotic Sword God' ? '/c' : '/e', name: n));
        await services.db.libraryDao.setInLibrary(id, true);
      }
    });
    Future<void> settle([int rounds = 10]) async {
      for (var i = 0; i < rounds; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: const YxReaderApp(),
    ));
    await settle();
    expect(find.text("Emperor's Domination"), findsOneWidget);

    // Search the library as you type.
    await tester.tap(find.byTooltip('Search'));
    await settle(4);
    await tester.enterText(find.byType(TextField), 'chaotic');
    await settle(3);
    expect(find.text('Chaotic Sword God'), findsOneWidget);
    expect(find.text("Emperor's Domination"), findsNothing);
    expect(find.text('Search all sources for "chaotic"'), findsOneWidget, reason: 'the way on, even with matches');

    // Nothing matches: the way on is the main thing.
    await tester.enterText(find.byType(TextField), 'dragon');
    await settle(3);
    expect(find.textContaining('Nothing in your library matches "dragon"'), findsOneWidget);
    await tester.tap(find.text('Search all sources'));
    // Wait for every source to answer (loading the plugins takes a moment, longer when tests run together).
    final done = find.textContaining('sources have results');
    for (var i = 0; i < 100 && done.evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await settle(3);

    // Every installed source was asked; results by source.
    expect(find.text('Source A'), findsOneWidget);
    expect(find.text('Emperor Rising dragon'), findsOneWidget);
    expect(find.text('Another dragon'), findsOneWidget);
    expect(find.text('2 results'), findsOneWidget);
    expect(find.text('Source B'), findsOneWidget);
    expect(find.textContaining('site down'), findsOneWidget, reason: 'a failing source is listed, with Retry');
    expect(find.text('Retry'), findsOneWidget);
    expect(find.textContaining('No results in: Source C'), findsOneWidget);
    expect(find.text('1 of 3 sources have results'), findsOneWidget);
    // The result that is already in the library says so; the other doesn't.
    expect(find.text('In library'), findsOneWidget, reason: "'Emperor Rising' is srcA /e, a novel already in the library");

    // Tapping a result opens the novel (where it can be added to the library).
    await tester.tap(find.text('Another dragon'));
    await settle(12);
    expect(find.byType(NovelScreen), findsOneWidget);
    expect(find.text('Novel at /a'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    await settle(5);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
    await tester.pump();
  });
}
