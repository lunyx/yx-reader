import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/book_folders/folder_access.dart';
import 'package:yx_reader/book_folders/book_folder_files_screen.dart';
import 'package:yx_reader/book_folders/book_folder_source.dart';
import 'package:yx_reader/router.dart';
import 'support/book_folder.dart';

class _Pick extends FileSystemFolderAccess {
  _Pick(this.path);
  final String path;
  @override
  Future<PickedFolder?> pick() async => PickedFolder(id: path, display: path);

  // As on Android: the permission is held for the chosen folder only, not for each folder inside it.
  @override
  Future<bool> canOpen(String folderId) async => folderId == path && await super.canOpen(folderId);
}

void main() {
  late Directory root, data;
  late AppServices services;

  Future<void> settle(WidgetTester tester, [int rounds = 8]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> start(WidgetTester tester, {bool enable = true}) async {
    await tester.runAsync(() async {
      root = await Directory.systemTemp.createTemp('yx_files');
      data = await Directory.systemTemp.createTemp('yx_files_data');
      Directory('${root.path}/Overlord/extras').createSync(recursive: true);
      Directory('${root.path}/Another').createSync();
      File('${root.path}/Overlord/Vol 1.epub').writeAsBytesSync(List.filled(2048, 1));
      File('${root.path}/Overlord/cover.jpg').writeAsBytesSync([1, 2, 3]);
      File('${root.path}/Overlord/extras/notes.txt').writeAsStringSync('hello');
      File('${root.path}/readme.txt').writeAsStringSync('about this folder');
      services = await AppServices.create(
          db: AppDatabase.memory(), dataDir: data, cookies: MemoryCookieStore(), scheduleCleanup: false, folderAccess: _Pick(root.path));
      if (enable) await enableLocalFolder(services);
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: const MaterialApp(home: BookFolderFilesScreen(sourceId: 'local')),
    ));
    await settle(tester);
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 4);
    await tester.runAsync(() async {
      await services.dispose();
      await root.delete(recursive: true);
      await data.delete(recursive: true);
    });
    await tester.pump();
  }

  testWidgets('lists everything in the Local folder (folders first, unrelated files too); folders open, files do not', (tester) async {
    await start(tester);
    expect(find.text('Local'), findsOneWidget);
    final names = tester.widgetList<ListTile>(find.byType(ListTile)).map((t) => (t.title! as Text).data).toList();
    expect(names, ['Another', 'Overlord', 'readme.txt'], reason: 'folders first, then files; nothing filtered out');
    expect(find.textContaining('17 B'), findsOneWidget, reason: 'a file shows its size');
    await tester.tap(find.text('readme.txt'));
    await settle(tester, 2);
    expect(find.text('readme.txt'), findsOneWidget, reason: 'a file is not opened');

    await tester.tap(find.text('Overlord'));
    await settle(tester);
    expect(find.text('Local / Overlord'), findsOneWidget);
    expect(tester.widgetList<ListTile>(find.byType(ListTile)).map((t) => (t.title! as Text).data), ['extras', 'cover.jpg', 'Vol 1.epub']);
    expect(find.textContaining('2.0 KB'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('up goes back one folder at a time and stops at the Local folder; the system Back does the same', (tester) async {
    await start(tester);
    await tester.tap(find.text('Overlord'));
    await settle(tester);
    await tester.tap(find.text('extras'));
    await settle(tester);
    expect(find.text('Local / Overlord / extras'), findsOneWidget);
    expect(find.text('notes.txt'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('files-up')));
    await settle(tester);
    expect(find.text('Local / Overlord'), findsOneWidget);
    await tester.binding.handlePopRoute(); // Back goes up too
    await settle(tester);
    expect(find.text('Local'), findsOneWidget);
    expect(find.byKey(const ValueKey('files-up')), findsNothing, reason: 'nothing above the Local folder');
    await finish(tester);
  });

  testWidgets('with Local off or the folder gone it says so', (tester) async {
    await start(tester, enable: false);
    expect(find.textContaining('not set'), findsOneWidget);
    await finish(tester);
  });

  test('locations: the file navigator and a volume or chapter of a book', () {
    expect(bookFolderFilesLocation('folder:1'), '/book-folder/files?folder=folder%3A1');
    final uri = Uri.parse(viewOriginalLocation('local', 'Over lord', 'Vol 1.epub', key: 'OEBPS/c.xhtml#a'));
    expect(uri.path, '/original');
    expect({...uri.queryParameters}, {'folder': 'local', 'novel': 'Over lord', 'file': 'Vol 1.epub', 'key': 'OEBPS/c.xhtml#a'});
    expect(Uri.parse(viewOriginalLocation('local', 'N', 'V.epub')).queryParameters.containsKey('key'), isFalse);
    final parts = BookFolderSource.parseChapterPath('Over lord/Vol 1.epub|OEBPS/c.xhtml#a')!;
    expect((parts.novel, parts.file, parts.key), ('Over lord', 'Vol 1.epub', 'OEBPS/c.xhtml#a'));
    expect(BookFolderSource.parseChapterPath('/online/chapter'), isNull);
  });
}
