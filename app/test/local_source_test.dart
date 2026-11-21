import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/local/folder_access.dart';
import 'package:yx_reader/local/local_source.dart';
import 'package:yx_reader/sources/sources_screen.dart';

/// A folder the test controls; the picker answers with [picked] (null: cancelled).
class FakeAccess implements FolderAccess {
  PickedFolder? picked = const PickedFolder(id: 'tree://books', display: 'primary:Books');
  var picks = 0;
  var open = true;
  var entries = <FolderEntry>[
    const FolderEntry(id: 'a', name: 'Overlord', isDir: true),
    const FolderEntry(id: 'b', name: 'Re Zero 10', isDir: true),
    const FolderEntry(id: 'c', name: 'Re Zero 2', isDir: true),
    const FolderEntry(id: 'd', name: 'notes.txt', isDir: false, size: 3),
  ];
  @override
  Future<PickedFolder?> pick() async {
    picks++;
    return picked;
  }

  @override
  Future<bool> canOpen(String folderId) async => open;
  @override
  Future<List<FolderEntry>> list(String folderId) async => entries;
  @override
  Future<Uint8List> readRange(String fileId, int start, int count) => throw UnimplementedError();
  @override
  Stream<List<int>> openRead(String fileId) => throw UnimplementedError();
}

void main() {
  test('natural order: Vol 2 before Vol 10, ignoring case', () {
    final names = ['Vol 10', 'vol 2', 'Vol 1', 'Vol 2b'];
    expect(([...names]..sort(compareNatural)), ['Vol 1', 'vol 2', 'Vol 2b', 'Vol 10']);
  });

  group('LocalSource', () {
    test('browsing lists the subfolders in natural order; search filters them by words; one page only', () async {
      final access = FakeAccess();
      final source = LocalSource(access: access, settings: () async => const LocalSettings(enabled: true, folderId: 'tree://books'));
      expect((await source.popularNovels(localPluginId, 1)).map((n) => n.name), ['Overlord', 'Re Zero 2', 'Re Zero 10']);
      expect((await source.popularNovels(localPluginId, 2)), isEmpty);
      expect((await source.searchNovels(localPluginId, 're 10', 1)).map((n) => n.path), ['Re Zero 10']);
      expect((await source.searchNovels(localPluginId, 'nothing', 1)), isEmpty);
    });

    test('not set, or the folder cannot be opened: a clear message', () async {
      final access = FakeAccess()..open = false;
      final off = LocalSource(access: access, settings: () async => const LocalSettings());
      await expectLater(off.popularNovels(localPluginId, 1), throwsA(isA<LocalFolderUnavailable>()));
      final gone = LocalSource(access: access, settings: () async => const LocalSettings(enabled: true, folderId: 'x', display: 'primary:Books'));
      await expectLater(gone.popularNovels(localPluginId, 1), throwsA(predicate((e) => e.toString().contains('primary:Books'))));
    });

    test('the router sends Local to it and everything else to the plugin host', () async {
      final calls = <String>[];
      final router = SourceRouter(plugins: _Recorder(calls), local: _Recorder(calls, name: 'local'));
      await router.searchNovels(localPluginId, 'a', 1);
      await router.parseChapter('some.plugin', '/c');
      expect(calls, ['local:search', 'plugin:chapter']);
    });
  });

  group('turning Local on and off', () {
    late AppServices services;
    late Directory dir;
    late FakeAccess access;

    Future<void> start() async {
      dir = await Directory.systemTemp.createTemp('yx_local_test');
      access = FakeAccess();
      services = await AppServices.create(
          db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false, folderAccess: access);
    }

    Future<void> finish() async {
      await services.dispose();
      await dir.delete(recursive: true);
    }

    test('off by default; enabling asks for the folder, cancelling keeps it off; it then shows as an installed source', () async {
      await start();
      final m = services.local;
      expect((await m.settings()).enabled, isFalse);
      access.picked = null;
      expect(await m.enable(), isFalse);
      expect((await m.settings()).enabled, isFalse);
      expect(await services.db.sourcesDao.installedPluginById(localPluginId), isNull);

      access.picked = const PickedFolder(id: 'tree://books', display: 'primary:Books');
      expect(await m.enable(), isTrue);
      final s = await m.settings();
      expect((s.enabled, s.folderId, s.display), (true, 'tree://books', 'primary:Books'));
      expect((await services.db.sourcesDao.installedPluginById(localPluginId))!.name, 'Local');
      expect((await services.plugins.ensureLoaded(localPluginId)).name, 'Local');
      expect((await services.sources.popularNovels(localPluginId, 1)).first.name, 'Overlord');
      await finish();
    });

    test('turning it off keeps the folder (no picker next time); deleting forgets it', () async {
      await start();
      final m = services.local;
      await m.enable();
      await m.disable();
      expect((await m.settings()).enabled, isFalse);
      expect((await m.settings()).folderId, 'tree://books');
      expect(await services.db.sourcesDao.installedPluginById(localPluginId), isNull);
      final picks = access.picks;
      await m.enable();
      expect(access.picks, picks, reason: 'the stored folder is used');
      expect((await services.db.sourcesDao.installedPluginById(localPluginId)), isNotNull);

      await m.clear();
      expect((await m.settings()).folderId, isNull);
      expect((await m.settings()).enabled, isFalse);
      expect(await services.db.sourcesDao.installedPluginById(localPluginId), isNull);
      await m.enable();
      expect(access.picks, picks + 1, reason: 'asks again after the folder was forgotten');
      await finish();
    });
  });

  testWidgets('Browse > Repositories: the Local record turns it on (asking for the folder) and it appears under Installed with its path', (tester) async {
    late AppServices services;
    late Directory dir;
    late FakeAccess access;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_local_ui');
      access = FakeAccess();
      services = await AppServices.create(
          db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false, folderAccess: access);
    });
    Future<void> settle([int rounds = 8]) async {
      for (var i = 0; i < rounds; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: const MaterialApp(home: SourcesScreen()),
    ));
    await settle();
    expect(find.text('Local'), findsNothing, reason: 'not an installed source while off');
    await tester.tap(find.text('Repositories'));
    await settle();
    expect(find.byKey(const ValueKey('local-record')), findsOneWidget);
    expect(tester.widget<SwitchListTile>(find.byKey(const ValueKey('local-record'))).value, isFalse);

    await tester.tap(find.byKey(const ValueKey('local-record')));
    await settle();
    expect(access.picks, 1);
    expect(tester.widget<SwitchListTile>(find.byKey(const ValueKey('local-record'))).value, isTrue);
    expect(find.text('primary:Books'), findsOneWidget);

    await tester.tap(find.text('Installed'));
    await settle();
    expect(find.text('Local'), findsOneWidget);
    expect(find.text('primary:Books'), findsOneWidget);

    await tester.tap(find.text('Repositories'));
    await settle();
    await tester.tap(find.byTooltip('Forget the folder'));
    await settle();
    expect(tester.widget<SwitchListTile>(find.byKey(const ValueKey('local-record'))).value, isFalse);
    expect(find.text('primary:Books'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await settle(5);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
    await tester.pump();
  });
}

/// Records which side a call went to.
class _Recorder implements SourceCalls {
  _Recorder(this.calls, {this.name = 'plugin'});
  final List<String> calls;
  final String name;
  @override
  Future<List<NovelItem>> popularNovels(String pluginId, int page, {bool showLatest = false, Map<String, Object?>? filters}) async => const [];
  @override
  Future<List<NovelItem>> searchNovels(String pluginId, String term, int page) async {
    calls.add('$name:search');
    return const [];
  }

  @override
  Future<SourceNovel> parseNovel(String pluginId, String novelPath) => throw UnimplementedError();
  @override
  Future<SourcePage> parsePage(String pluginId, String novelPath, String page) => throw UnimplementedError();
  @override
  Future<String> parseChapter(String pluginId, String chapterPath) async {
    calls.add('$name:chapter');
    return '';
  }

  @override
  Future<String> resolveUrl(String pluginId, String path, {bool isNovel = false}) async => path;
}
