import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/book_folders/book_folders.dart';
import 'package:yx_reader/book_folders/folder_access.dart';
import 'package:yx_reader/book_folders/book_folder_source.dart';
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

  group('BookFolderSource', () {
    test('browsing lists the subfolders in natural order; search filters them by words; one page only', () async {
      final access = FakeAccess();
      final source = BookFolderSource(access: access, settings: () async => const BookFolderSettings(enabled: true, folderId: 'tree://books'));
      expect((await source.popularNovels(localFolderId, 1)).map((n) => n.name), ['Overlord', 'Re Zero 2', 'Re Zero 10']);
      expect((await source.popularNovels(localFolderId, 2)), isEmpty);
      expect((await source.searchNovels(localFolderId, 're 10', 1)).map((n) => n.path), ['Re Zero 10']);
      expect((await source.searchNovels(localFolderId, 'nothing', 1)), isEmpty);
    });

    test('not set, or the folder cannot be opened: a clear message', () async {
      final access = FakeAccess()..open = false;
      final off = BookFolderSource(access: access, settings: () async => const BookFolderSettings());
      await expectLater(off.popularNovels(localFolderId, 1), throwsA(isA<BookFolderUnavailable>()));
      final gone = BookFolderSource(access: access, settings: () async => const BookFolderSettings(enabled: true, folderId: 'x', display: 'primary:Books'));
      await expectLater(gone.popularNovels(localFolderId, 1), throwsA(predicate((e) => e.toString().contains('primary:Books'))));
    });

    test('the router sends Local to it and everything else to the plugin host', () async {
      final calls = <String>[];
      final router = SourceRouter(plugins: _Recorder(calls), bookFolders: _Recorder(calls, name: 'bookFolders'));
      await router.searchNovels(localFolderId, 'a', 1);
      await router.parseChapter('some.plugin', '/c');
      expect(calls, ['bookFolders:search', 'plugin:chapter']);
    });
  });

  group('book folders', () {
    late AppServices services;
    late Directory dir;
    late FakeAccess access;
    late MemorySecretStore secrets;

    Future<void> start() async {
      dir = await Directory.systemTemp.createTemp('yx_local_test');
      access = FakeAccess();
      secrets = MemorySecretStore();
      services = await AppServices.create(
          db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false, folderAccess: access, secrets: secrets);
    }

    Future<void> finish() async {
      await services.dispose();
      await dir.delete(recursive: true);
    }

    test('none at first; adding one asks for the folder (cancelling adds nothing); it shows as an installed source under its name', () async {
      await start();
      final f = services.bookFolders;
      expect(await f.all(), isEmpty);
      access.picked = null;
      expect(await f.addDevice('Phone'), isNull);
      expect(await f.all(), isEmpty);

      access.picked = const PickedFolder(id: 'tree://books', display: 'primary:Books');
      final id = (await f.addDevice('Phone'))!;
      expect(id, startsWith('folder:'));
      expect(isBookFolder(id), isTrue);
      final row = (await f.byId(id))!;
      expect((row.name, row.kind, row.location, row.display, row.enabled), ('Phone', BookFolderKind.device, 'tree://books', 'primary:Books', true));
      final installed = (await services.db.sourcesDao.installedPluginById(id))!;
      expect((installed.name, installed.site), ('Phone', 'On this device · primary:Books'));
      expect((await services.plugins.ensureLoaded(id)).name, 'Phone');
      expect((await services.sources.popularNovels(id, 1)).first.name, 'Overlord');
      await f.rename(id, 'Tablet');
      expect((await services.db.sourcesDao.installedPluginById(id))!.name, 'Tablet');
      expect((await services.plugins.ensureLoaded(id)).name, 'Tablet');
      await finish();
    });

    test('turning one off keeps the folder (no picker next time); deleting forgets it and only it', () async {
      await start();
      final f = services.bookFolders;
      final a = (await f.addDevice('A'))!;
      final b = (await f.addDevice('B'))!;
      await f.setEnabled(a, false);
      expect((await f.byId(a))!.enabled, isFalse);
      expect((await f.byId(a))!.location, 'tree://books');
      expect(await services.db.sourcesDao.installedPluginById(a), isNull);
      final picks = access.picks;
      expect(await f.setEnabled(a, true), isTrue);
      expect(access.picks, picks, reason: 'the stored folder is used');
      expect(await services.db.sourcesDao.installedPluginById(a), isNotNull);

      await f.delete(a);
      expect((await f.all()).map((x) => x.id), [b]);
      expect(await services.db.sourcesDao.installedPluginById(a), isNull);
      expect(await services.db.sourcesDao.installedPluginById(b), isNotNull);
      await expectLater(services.sources.popularNovels(a, 1), throwsA(isA<BookFolderUnavailable>()));
      await finish();
    });

    test('a WebDAV address must be https; a bare host gets https:// and a trailing slash', () async {
      await start();
      final f = services.bookFolders;
      // Only https addresses (Android allows plain http to this device only).
      expect(BookFolders.normalizeAddress('http://127.0.0.1/books'), isNull);
      expect(BookFolders.normalizeAddress('nas.example.com/books')?.toString(), 'https://nas.example.com/books/');
      final r = await f.addWebDav('NAS', 'http://nas/books/');
      expect((r.ok, r.message), (false, 'Enter an https:// address.'));
      expect(await f.all(), isEmpty);
      await finish();
    });
  });

  testWidgets('Browse > Repositories: Add book folder on this device asks for a name and the folder; it appears under Installed', (tester) async {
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
    await tester.tap(find.text('Repositories'));
    await settle();
    await tester.tap(find.byKey(const ValueKey('add-book-folder')));
    await settle();
    await tester.tap(find.text('On this device'));
    await settle();
    await tester.enterText(find.byType(TextField), 'Phone');
    await tester.tap(find.text('OK'));
    await settle();
    expect(access.picks, 1);
    final id = (await tester.runAsync(() => services.bookFolders.all()))!.single.id;
    Switch switchOf(String id) =>
        tester.widget<Switch>(find.descendant(of: find.byKey(ValueKey('book-folder-$id')), matching: find.byType(Switch)));
    expect(switchOf(id).value, isTrue);
    expect(find.text('On this device · primary:Books'), findsOneWidget);

    await tester.tap(find.text('Installed'));
    await settle();
    expect(find.text('Phone'), findsOneWidget);
    expect(find.text('On this device · primary:Books'), findsOneWidget);

    await tester.tap(find.text('Repositories'));
    await settle();
    expect(tester.getTopLeft(find.text('Add book folder')).dx, tester.getTopLeft(find.text('Phone')).dx,
        reason: 'Add book folder lines up with the folders below it');
    await tester.tap(find.text('On this device · primary:Books'));
    await settle();
    expect(switchOf(id).value, isTrue, reason: 'tapping the row is not the switch');
    await tester.tap(find.descendant(of: find.byKey(ValueKey('book-folder-$id')), matching: find.byType(Switch)));
    await settle();
    expect(switchOf(id).value, isFalse);
    await tester.tap(find.byTooltip('Book folder options'));
    await settle();
    await tester.tap(find.text('Delete'));
    await settle();
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await settle();
    expect(find.byKey(ValueKey('book-folder-$id')), findsNothing);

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
