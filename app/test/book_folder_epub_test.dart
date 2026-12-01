// The Local source reading real EPUB files from a real folder.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/book_folders/epub.dart' show EpubSummary;
import 'package:yx_reader/book_folders/folder_access.dart';
import 'package:yx_reader/book_folders/book_folder_source.dart';
import 'package:yx_reader/settings/app_settings.dart';

import 'support/epub_builder.dart';
import 'support/book_folder.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized(); // the download notification checks the app's lifecycle
  serviceTests();
  scanTests();
  late Directory root;
  late BookFolderSource source;

  Future<void> epub(String novel, String file, {String title = 'T', String? index, List<String> chapters = const ['One', 'Two']}) async {
    final dir = Directory('${root.path}/$novel')..createSync(recursive: true);
    File('${dir.path}/$file').writeAsBytesSync(buildEpub(
      docs: [for (var i = 0; i < chapters.length; i++) Doc('c$i.xhtml', '<p>${chapters[i]} of $file</p>')],
      toc: tocOf([for (var i = 0; i < chapters.length; i++) (chapters[i], 'c$i.xhtml')]),
      title: title,
      creator: 'Author A',
      calibreIndex: index,
    ));
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('yx_local_epub');
    addTearDown(() => root.deleteSync(recursive: true));
    source = BookFolderSource(
      access: FileSystemFolderAccess(),
      settings: () async => BookFolderSettings(enabled: true, folderId: root.path, display: root.path),
    );
  });

  test('an empty top level (a drive or share that is not mounted) is "not available", and marks nothing missing', () async {
    final store = MemoryBookFolderVolumeStore();
    source = BookFolderSource(access: FileSystemFolderAccess(), settings: () async => BookFolderSettings(enabled: true, folderId: root.path, display: root.path, name: 'NAS'), store: store);
    await epub('Overlord', 'Vol 1.epub', chapters: ['One A']);
    final path = (await source.parseNovel(localFolderId, 'Overlord')).chapters.single.path;
    Directory('${root.path}/Overlord').deleteSync(recursive: true); // the mount point, empty
    expect(root.listSync(), isEmpty);
    await expectLater(source.parseNovel(localFolderId, 'Overlord'), throwsA(predicate((e) => e is BookFolderUnavailable && e.reason.contains('"NAS" is empty right now'))));
    await expectLater(source.parseChapter(localFolderId, path), throwsA(isA<BookFolderUnavailable>()));
    await expectLater(source.popularNovels(localFolderId, 1), throwsA(isA<BookFolderUnavailable>()));
    expect((await store.volumes('Overlord')).single.missing, isFalse, reason: 'not marked missing');
    expect(await source.unavailableReason(), contains('empty right now'));
    // Never read anything: an empty folder is just empty.
    final fresh = BookFolderSource(access: FileSystemFolderAccess(), settings: () async => BookFolderSettings(enabled: true, folderId: root.path, display: root.path));
    expect(await fresh.popularNovels(localFolderId, 1), isEmpty);
    expect(await fresh.unavailableReason(), isNull);
  });

  test('a novel is its folder: volumes are sections named by file, in natural file order; chapters keep their book order', () async {
    await epub('Overlord', 'Vol 10.epub', chapters: ['Ten A']);
    await epub('Overlord', 'Vol 2.epub', chapters: ['Two A', 'Two B']);
    await epub('Overlord', 'Vol 1.epub', chapters: ['One A']);
    File('${root.path}/Overlord/cover.jpg').writeAsBytesSync([1, 2, 3]);
    File('${root.path}/Overlord/notes.txt').writeAsStringSync('not a book');

    final novel = await source.parseNovel(localFolderId, 'Overlord');
    expect(novel.name, 'Overlord');
    expect(novel.author, 'Author A');
    expect(novel.chapters.map((c) => (c.page, c.name)), [('Vol 1', 'One A'), ('Vol 2', 'Two A'), ('Vol 2', 'Two B'), ('Vol 10', 'Ten A')]);
    expect(novel.chapters.first.path, 'Overlord/Vol 1.epub|OEBPS/c0.xhtml');
  });

  test("the books' own series order wins over file names when every volume gives one", () async {
    await epub('Series', 'a.epub', index: '2', chapters: ['Second']);
    await epub('Series', 'b.epub', index: '1', chapters: ['First']);
    final novel = await source.parseNovel(localFolderId, 'Series');
    expect(novel.chapters.map((c) => c.name), ['First', 'Second']);
  });

  test('a chapter is read from its file by the path in the list', () async {
    await epub('Overlord', 'Vol 1.epub', chapters: ['One A', 'One B']);
    final novel = await source.parseNovel(localFolderId, 'Overlord');
    final html = await source.parseChapter(localFolderId, novel.chapters[1].path);
    expect(html, contains('One B of Vol 1.epub'));
    expect(html, isNot(contains('One A')));
  });

  test('a damaged file does not hide the others; a folder with nothing readable, or a missing one, says so', () async {
    await epub('Mixed', 'Good.epub', chapters: ['Fine']);
    File('${root.path}/Mixed/Broken.epub').writeAsBytesSync(List.filled(300, 9));
    expect((await source.parseNovel(localFolderId, 'Mixed')).chapters.map((c) => c.name), ['Fine']);

    Directory('${root.path}/Empty').createSync();
    await expectLater(source.parseNovel(localFolderId, 'Empty'), throwsA(isA<BookFolderUnavailable>()));
    Directory('${root.path}/OnlyBroken').createSync();
    File('${root.path}/OnlyBroken/Bad.epub').writeAsBytesSync(List.filled(300, 9));
    await expectLater(source.parseNovel(localFolderId, 'OnlyBroken'), throwsA(isA<FormatException>()));
    await expectLater(source.parseNovel(localFolderId, 'Gone'), throwsA(predicate((e) => e.toString().contains('not in "Book folder"')))); 
  });

  test('a chapter whose file changed or was removed says so', () async {
    await epub('Overlord', 'Vol 1.epub', chapters: ['One A']);
    final path = (await source.parseNovel(localFolderId, 'Overlord')).chapters.single.path;
    // The same file name, a different book (other documents): the old place is gone.
    File('${root.path}/Overlord/Vol 1.epub').writeAsBytesSync(
        buildEpub(docs: [Doc('new.xhtml', '<p>Rewritten</p>')], toc: tocOf([('Rewritten', 'new.xhtml')])));
    await expectLater(source.parseChapter(localFolderId, path), throwsA(predicate((e) => e.toString().contains('no longer in'))));
    File('${root.path}/Overlord/Vol 1.epub').deleteSync();
    await expectLater(source.parseChapter(localFolderId, path), throwsA(predicate((e) => e.toString().contains('not in the folder'))));
  });

  test('images in a chapter point at their place in the book', () async {
    final dir = Directory('${root.path}/Pics')..createSync();
    File('${dir.path}/Vol 1.epub').writeAsBytesSync(buildEpub(
      docs: [Doc('c.xhtml', '<p>text <img src="images/a.png"/></p>')],
      toc: tocOf([('One', 'c.xhtml')]),
      images: {'images/a.png': [1, 2, 3]},
    ));
    final novel = await source.parseNovel(localFolderId, 'Pics');
    final html = await source.parseChapter(localFolderId, novel.chapters.single.path);
    expect(html, contains('src="epub-image:Pics/Vol 1.epub|OEBPS/images/a.png"'));
    expect(await source.imageBytes('epub-image:Pics/Vol 1.epub|OEBPS/images/a.png'), [1, 2, 3], reason: 'the reader gets the bytes from the book');
  });

  test("the novel's cover is the first volume's cover image", () async {
    final dir = Directory('${root.path}/Covered')..createSync();
    File('${dir.path}/Vol 1.epub').writeAsBytesSync(buildEpub(
      docs: [Doc('c.xhtml', '<p>text</p>')],
      toc: tocOf([('One', 'c.xhtml')]),
      images: {'images/cover.png': [7, 7]},
      coverImage: 'images/cover.png',
    ));
    final novel = await source.parseNovel(localFolderId, 'Covered');
    expect(novel.cover, 'epub-image:Covered/Vol 1.epub|OEBPS/images/cover.png');
    expect(await source.imageBytes(novel.cover!), [7, 7]);
    await expectLater(source.imageBytes('http://x/y.png'), throwsFormatException);
  });

  test('browsing and searching show the cover of a novel that has been read before; before that, none', () async {
    final dir = Directory('${root.path}/Covered')..createSync();
    File('${dir.path}/Vol 1.epub').writeAsBytesSync(buildEpub(
      docs: [Doc('c.xhtml', '<p>text</p>')],
      toc: tocOf([('One', 'c.xhtml')]),
      images: {'images/cover.png': [7, 7]},
      coverImage: 'images/cover.png',
    ));
    expect((await source.popularNovels(localFolderId, 1)).single.cover, isNull);
    await source.parseNovel(localFolderId, 'Covered');
    expect((await source.popularNovels(localFolderId, 1)).single.cover, 'epub-image:Covered/Vol 1.epub|OEBPS/images/cover.png');
    expect((await source.searchNovels(localFolderId, 'covered', 1)).single.cover, isNotNull);
  });
}

/// A folder picker that answers with a given folder.
class _Pick extends FileSystemFolderAccess {
  _Pick(this.path);
  final String path;
  @override
  Future<PickedFolder?> pick() async => PickedFolder(id: path, display: path);
}

void serviceTests() {
  late Directory root, data;
  late AppServices services;

  setUp(() async {
    root = Directory.systemTemp.createTempSync('yx_local_service');
    data = Directory.systemTemp.createTempSync('yx_local_data');
    for (final v in [('Vol 2', 'Two'), ('Vol 1', 'One')]) {
      final dir = Directory('${root.path}/Overlord')..createSync(recursive: true);
      File('${dir.path}/${v.$1}.epub').writeAsBytesSync(buildEpub(
        docs: [Doc('c0.xhtml', '<p>${v.$2} first</p>'), Doc('c1.xhtml', '<p>${v.$2} second</p>')],
        toc: tocOf([('${v.$2} A', 'c0.xhtml'), ('${v.$2} B', 'c1.xhtml')]),
      ));
    }
    services = await AppServices.create(
        db: AppDatabase.memory(), dataDir: data, cookies: MemoryCookieStore(), scheduleCleanup: false, folderAccess: _Pick(root.path));
    await enableLocalFolder(services);
  });
  tearDown(() async {
    await services.dispose();
    root.deleteSync(recursive: true);
    data.deleteSync(recursive: true);
  });

  test('a local novel is added like any: its volumes become sections in order, and chapters read from the files', () async {
    expect((await services.sources.popularNovels(localFolderId, 1)).map((n) => n.name), ['Overlord']);
    final id = await services.novels.openNovel(localFolderId, 'Overlord');
    final list = await services.db.libraryDao.watchChapters(id).first;
    expect(list.map((c) => (c.chapter.section, c.chapter.name)), [('Vol 1', 'One A'), ('Vol 1', 'One B'), ('Vol 2', 'Two A'), ('Vol 2', 'Two B')]);
    final novel = (await services.db.libraryDao.novelById(id))!;
    expect(await services.novels.chapterHtml(novel, list[2].chapter.path), contains('Two first'));
    // Opened again: the stored list is used, in the same order.
    expect(await services.novels.openNovel(localFolderId, 'Overlord'), id);
    expect((await services.db.libraryDao.watchChapters(id).first).map((c) => c.chapter.name), ['One A', 'One B', 'Two A', 'Two B']);
  });

  void revise(String file) => File('${root.path}/Overlord/$file.epub').writeAsBytesSync(buildEpub(
        docs: [Doc('c0.xhtml', '<p>${file == 'Vol 1' ? 'One' : 'Two'} first, revised and longer</p>'), Doc('c1.xhtml', '<p>${file == 'Vol 1' ? 'One' : 'Two'} second</p>')],
        toc: tocOf([('${file == 'Vol 1' ? 'One' : 'Two'} A', 'c0.xhtml'), ('${file == 'Vol 1' ? 'One' : 'Two'} B', 'c1.xhtml')]),
      ));

  test('what was read of each file is kept in the database', () async {
    await services.novels.openNovel(localFolderId, 'Overlord');
    final rows = await services.db.sourcesDao.bookFolderVolumes('local', 'Overlord');
    expect(rows.map((r) => r.fileName).toSet(), {'Vol 1.epub', 'Vol 2.epub'});
    expect(rows.every((r) => r.sha256.length == 64 && r.size > 0 && !r.missing), isTrue);
  });

  test('a volume whose file changed loses its saved chapters, which are read again from the new file; other volumes keep theirs', () async {
    final id = await services.novels.openNovel(localFolderId, 'Overlord');
    final novel = (await services.db.libraryDao.novelById(id))!;
    final chapters = [for (final c in await services.db.libraryDao.watchChapters(id).first) c.chapter.path];
    await services.novels.downloadChapter(novel, chapters[0]); // Vol 1
    await services.novels.downloadChapter(novel, chapters[2]); // Vol 2
    revise('Vol 1');
    await services.novels.refreshNovel(localFolderId, 'Overlord');
    expect(await services.db.downloadsDao.downloadOf(id, chapters[0]), isNull, reason: 'the old text is dropped');
    expect(await services.db.downloadsDao.downloadOf(id, chapters[2]), isNotNull, reason: 'the other volume is untouched');
    expect(await services.novels.chapterHtml(novel, chapters[0]), contains('revised and longer'));
  });

  test('with automatic download on, the changed volume\'s chapters are fetched again by themselves (a started library novel)', () async {
    final id = await services.novels.openNovel(localFolderId, 'Overlord');
    final novel = (await services.db.libraryDao.novelById(id))!;
    await services.db.libraryDao.setInLibrary(id, true);
    final chapters = [for (final c in await services.db.libraryDao.watchChapters(id).first) c.chapter.path];
    await services.db.libraryDao.setRead(id, [chapters[0]], read: true); // started
    await services.novels.downloadChapter(novel, chapters[0]);
    await services.db.settingsDao.setSetting(updateSettingsKey, const UpdateSettings(autoDownload: true).toJson());
    revise('Vol 1');
    await services.novels.refreshNovel(localFolderId, 'Overlord');
    for (var i = 0; i < 100 && services.downloads.allProgress.isNotEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    final again = await services.db.downloadsDao.downloadOf(id, chapters[0]);
    expect(again, isNotNull, reason: 'downloaded again');
    final file = File('${data.path}/downloads/${again!.filePath}');
    expect(utf8.decode(gzip.decode(file.readAsBytesSync())), contains('revised and longer'), reason: 'with the new text');
  });

  test('a refresh that finds nothing new is quiet unless debug logging is on; one that read files is always in the log', () async {
    await services.novels.openNovel(localFolderId, 'Overlord');
    expect(services.log.entries.where((e) => e.message.contains('files checked in')).single.level.name, 'info', reason: 'the import read files');
    services.log.clear();
    await services.novels.refreshAndCount(localFolderId, 'Overlord'); // every open does this
    expect(services.log.entries.where((e) => e.message.startsWith('Local:')), isEmpty, reason: 'nothing read, nothing said');
    services.log.debugEnabled = true;
    await services.novels.refreshAndCount(localFolderId, 'Overlord');
    expect(services.log.entries.where((e) => e.message.contains('files checked in')).single.level.name, 'debug');
  });

  test('the app asks for one refresh of a novel at a time: a second ask while one is running shares it', () async {
    final results = await Future.wait([
      services.novels.refreshAndCount(localFolderId, 'Overlord'),
      services.novels.refreshAndCount(localFolderId, 'Overlord'),
    ]);
    expect(results[0].id, results[1].id);
    final reads = services.log.entries.where((e) => e.message.startsWith('Local: read ')).length;
    expect(reads, 2, reason: 'two volumes read once each, not twice');
  });

  test("progress and saved chapters follow a renamed file; nothing is counted as a new chapter", () async {
    final id = await services.novels.openNovel(localFolderId, 'Overlord');
    await services.db.libraryDao.setInLibrary(id, true);
    final novel = (await services.db.libraryDao.novelById(id))!;
    final before = [for (final c in await services.db.libraryDao.watchChapters(id).first) c.chapter.path];
    await services.db.libraryDao.setRead(id, [before[0]], read: true);
    await services.db.libraryDao.setBookmark(id, before[1], bookmarked: true);
    await services.novels.downloadChapter(novel, before[0]);

    File('${root.path}/Overlord/Vol 1.epub').renameSync('${root.path}/Overlord/Volume One.epub');
    final result = await services.novels.refreshAndCount(localFolderId, 'Overlord');
    expect(result.newChapters, 0, reason: 'the same chapters, found again');
    final after = await services.db.libraryDao.watchChapters(id).first;
    expect(after.map((c) => c.chapter.section), ['Vol 2', 'Vol 2', 'Volume One', 'Volume One'], reason: 'natural order of the file names');
    final one = after.where((c) => c.chapter.section == 'Volume One').toList();
    expect((one[0].read, one[0].downloaded, one[1].bookmarked), (true, true, true), reason: 'read mark, saved copy and bookmark moved');
    expect(await services.novels.chapterHtml(novel, one[0].chapter.path), contains('One first'));
    expect((await services.db.updatesDao.watchUpdates().first), isEmpty);
  });

  test('progress follows chapters of a rebuilt book; its saved copies are dropped (the text may differ)', () async {
    final id = await services.novels.openNovel(localFolderId, 'Overlord');
    final novel = (await services.db.libraryDao.novelById(id))!;
    final before = [for (final c in await services.db.libraryDao.watchChapters(id).first) c.chapter.path];
    await services.db.libraryDao.setRead(id, [before[1]], read: true);
    await services.novels.downloadChapter(novel, before[1]);
    File('${root.path}/Overlord/Vol 1.epub').writeAsBytesSync(buildEpub(
      docs: [Doc('new0.xhtml', '<p>One first, reflowed</p>'), Doc('new1.xhtml', '<p>One second, reflowed</p>')],
      toc: tocOf([('One A', 'new0.xhtml'), ('One B', 'new1.xhtml')]),
    ));
    await services.novels.refreshNovel(localFolderId, 'Overlord');
    final after = await services.db.libraryDao.watchChapters(id).first;
    expect(after[1].chapter.path, 'Overlord/Vol 1.epub|OEBPS/new1.xhtml');
    expect(after[1].read, isTrue, reason: 'matched by title: One B');
    expect(after[1].downloaded, isFalse, reason: 'the old text is dropped');
    expect(await services.novels.chapterHtml(novel, after[1].chapter.path), contains('reflowed'));
  });

  test('forgetting the scanned books keeps progress, bookmarks and downloads, and reads every file in full again', () async {
    final id = await services.novels.openNovel(localFolderId, 'Overlord');
    await services.db.libraryDao.setInLibrary(id, true);
    final novel = (await services.db.libraryDao.novelById(id))!;
    final paths = [for (final c in await services.db.libraryDao.watchChapters(id).first) c.chapter.path];
    await services.db.libraryDao.setRead(id, [paths[0]], read: true);
    await services.db.libraryDao.setBookmark(id, paths[1], bookmarked: true);
    await services.novels.downloadChapter(novel, paths[0]);
    expect(await services.bookFolders.rememberedCount(), 2);

    await services.bookFolders.forgetScanned();
    expect(await services.bookFolders.rememberedCount(), 0);
    final result = await services.novels.refreshAndCount(localFolderId, 'Overlord');
    expect(result.newChapters, 0, reason: 'the same chapters, found again');
    expect(await services.bookFolders.rememberedCount(), 2, reason: 'read again, in full');
    final after = await services.db.libraryDao.watchChapters(id).first;
    expect([for (final c in after) c.chapter.path], paths);
    expect((after[0].read, after[0].downloaded, after[1].bookmarked), (true, true, true));
  });

  test('a downloaded local chapter is read from the app, not the file', () async {
    final id = await services.novels.openNovel(localFolderId, 'Overlord');
    final novel = (await services.db.libraryDao.novelById(id))!;
    final first = (await services.db.libraryDao.watchChapters(id).first).first.chapter.path;
    expect(await services.novels.downloadChapter(novel, first), isTrue);
    File('${root.path}/Overlord/Vol 1.epub').deleteSync(); // the file is gone
    expect(await services.novels.chapterHtml(novel, first), contains('One first'));
  });
}

/// File access that counts what is read, and can hide sizes and times (as some Android providers do).
class _Counting extends FileSystemFolderAccess {
  _Counting({this.hideStats = false});
  final bool hideStats;
  var ranges = 0, streams = 0;
  @override
  Future<List<FolderEntry>> list(String folderId) async => [
        for (final e in await super.list(folderId))
          hideStats ? FolderEntry(id: e.id, name: e.name, isDir: e.isDir) : e,
      ];
  @override
  Future<Uint8List> readRange(String fileId, int start, int count) {
    ranges++;
    return super.readRange(fileId, start, count);
  }

  @override
  Stream<List<int>> openRead(String fileId) {
    streams++;
    return super.openRead(fileId);
  }
}

/// Lists files as the real ones, but never delivers any data.
class _Stalling extends FileSystemFolderAccess {
  @override
  Stream<List<int>> openRead(String fileId) => StreamController<List<int>>().stream;
}

/// Lists every file with a size that is not the real one.
class _Lying extends FileSystemFolderAccess {
  _Lying(this.size);
  final int size;
  @override
  Future<List<FolderEntry>> list(String folderId) async => [
        for (final e in await super.list(folderId)) FolderEntry(id: e.id, name: e.name, isDir: e.isDir, size: e.isDir ? e.size : size, modified: e.modified),
      ];
}

void scanTests() {
  late Directory root;
  late _Counting access;
  late BookFolderSource source;
  late MemoryBookFolderVolumeStore store;

  File vol(String file, List<String> chapters, {String novel = 'N'}) {
    final dir = Directory('${root.path}/$novel')..createSync(recursive: true);
    return File('${dir.path}/$file')
      ..writeAsBytesSync(buildEpub(
        docs: [for (var i = 0; i < chapters.length; i++) Doc('c$i.xhtml', '<p>${chapters[i]}</p>')],
        toc: tocOf([for (var i = 0; i < chapters.length; i++) (chapters[i], 'c$i.xhtml')]),
      ));
  }

  void make({bool hide = false}) {
    access = _Counting(hideStats: hide);
    store = MemoryBookFolderVolumeStore();
    source = BookFolderSource(access: access, settings: () async => BookFolderSettings(enabled: true, folderId: root.path, display: root.path), store: store);
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('yx_local_scan');
    addTearDown(() => root.deleteSync(recursive: true));
    make();
  });

  test('the first read hashes and parses; an unchanged file is not opened at all afterwards', () async {
    vol('Vol 1.epub', ['A', 'B']);
    await source.parseNovel(localFolderId, 'N');
    expect((access.streams, access.ranges), (1, 0), reason: 'one pass over the file: hashed and kept in memory, parsed from there (no small reads, each a slow call to the folder)');
    access.streams = access.ranges = 0;
    final again = await source.parseNovel(localFolderId, 'N');
    expect((access.streams, access.ranges), (0, 0), reason: 'same size and time: nothing read');
    expect(again.chapters.map((c) => c.name), ['A', 'B']);
    expect(source.takeChanged('N'), isEmpty);
  });

  test('importing several big books never holds this isolate for long: the hashing and parsing happen elsewhere', () async {
    final filler = '<p>${'The young master looked at the ancient sect and smiled as the elders trembled. ' * 400}</p>';
    final dir = Directory('${root.path}/Big')..createSync();
    for (var v = 1; v <= 4; v++) {
      File('${dir.path}/Vol $v.epub').writeAsBytesSync(buildEpub(
        docs: [for (var i = 0; i < 50; i++) Doc('c$i.xhtml', '<h1>Chapter $i</h1>$filler')],
        toc: tocOf([for (var i = 0; i < 50; i++) ('Chapter $i', 'c$i.xhtml')]),
      ));
    }
    var worst = Duration.zero;
    var last = Stopwatch()..start();
    final ticker = Stream.periodic(const Duration(milliseconds: 5)).listen((_) {
      if (last.elapsed > worst) worst = last.elapsed;
      last = Stopwatch()..start();
    });
    final timer = Stopwatch()..start();
    final novel = await source.parseNovel(localFolderId, 'Big');
    final took = timer.elapsed;
    if (last.elapsed > worst) worst = last.elapsed;
    await ticker.cancel();
    expect(novel.chapters.length, 200);
    expect(took, greaterThan(const Duration(milliseconds: 300)), reason: 'there was real work to do');
    // Here the longest wait is about 10 ms with the work in another isolate, and about 400 ms without.
    expect(worst, lessThan(const Duration(milliseconds: 120)), reason: 'but this isolate kept turning (took $took, longest wait $worst)');
  });

  test('a book of many pages is still one read of the file, however many pages it has', () async {
    final dir = Directory('${root.path}/N')..createSync(recursive: true);
    File('${dir.path}/Vol 1.epub').writeAsBytesSync(buildEpub(
      docs: [for (var i = 0; i < 80; i++) Doc('c$i.xhtml', '<p>${'The young master looked at the ancient sect. ' * 3}</p>')],
      toc: tocOf([for (var i = 0; i < 80; i++) ('Chapter $i', 'c$i.xhtml')]),
    ));
    await source.parseNovel(localFolderId, 'N');
    expect((access.streams, access.ranges), (1, 0));
  });

  test('two refreshes of the same novel at once read each file once', () async {
    vol('Vol 1.epub', ['A']);
    vol('Vol 2.epub', ['B']);
    await Future.wait([source.parseNovel(localFolderId, 'N'), source.parseNovel(localFolderId, 'N')]);
    expect(access.streams, 2, reason: 'two files, one read each, not four');
  });

  test('a new modified time with the same content is hashed but not parsed again, and is not a change', () async {
    final f = vol('Vol 1.epub', ['A']);
    await source.parseNovel(localFolderId, 'N');
    access.streams = access.ranges = 0;
    f.setLastModifiedSync(DateTime.now().add(const Duration(days: 1))); // copied or synced
    await source.parseNovel(localFolderId, 'N');
    expect((access.streams, access.ranges), (1, 0), reason: 'hashed, not parsed');
    expect(source.takeChanged('N'), isEmpty);
    access.streams = 0;
    await source.parseNovel(localFolderId, 'N');
    expect(access.streams, 0, reason: 'the new time was remembered');
  });

  test('a changed file is parsed again, reported as changed, and its new chapters appear', () async {
    vol('Vol 1.epub', ['A', 'B']);
    await source.parseNovel(localFolderId, 'N');
    vol('Vol 1.epub', ['A', 'B', 'C']); // edited: more chapters, so a different size
    final novel = await source.parseNovel(localFolderId, 'N');
    expect(novel.chapters.map((c) => c.name), ['A', 'B', 'C']);
    expect(source.takeChanged('N'), {'Vol 1.epub'});
    expect(source.takeChanged('N'), isEmpty, reason: 'reported once');
  });

  test('a new volume is added; a removed one is kept with its chapters (marked missing), and comes back when the file does', () async {
    vol('Vol 1.epub', ['One']);
    vol('Vol 2.epub', ['Two']);
    await source.parseNovel(localFolderId, 'N');
    final vol2 = File('${root.path}/N/Vol 2.epub').readAsBytesSync();
    File('${root.path}/N/Vol 2.epub').deleteSync();
    vol('Vol 3.epub', ['Three']);
    var novel = await source.parseNovel(localFolderId, 'N');
    expect(novel.chapters.map((c) => (c.page, c.name)), [('Vol 1', 'One'), ('Vol 2', 'Two'), ('Vol 3', 'Three')], reason: 'the missing volume keeps its place');
    expect((await store.volumes('N')).firstWhere((v) => v.fileName == 'Vol 2.epub').missing, isTrue);
    await expectLater(source.parseChapter(localFolderId, novel.chapters[1].path), throwsA(predicate((e) => e.toString().contains('not in the folder'))));

    File('${root.path}/N/Vol 2.epub').writeAsBytesSync(vol2); // the very same file again (a rebuilt zip would differ by its timestamps)
    novel = await source.parseNovel(localFolderId, 'N');
    expect((await store.volumes('N')).firstWhere((v) => v.fileName == 'Vol 2.epub').missing, isFalse);
    expect(await source.parseChapter(localFolderId, novel.chapters[1].path), contains('Two'));
    expect(source.takeChanged('N'), isEmpty, reason: 'same content: not a change');
  });

  test('a renamed file is the same volume: listed once, with its chapters mapped to the new name, and not a change', () async {
    final f = vol('Vol 1.epub', ['A', 'B']);
    await source.parseNovel(localFolderId, 'N');
    f.renameSync('${root.path}/N/Volume One.epub');
    final novel = await source.parseNovel(localFolderId, 'N');
    expect(novel.chapters.map((c) => (c.page, c.name)), [('Volume One', 'A'), ('Volume One', 'B')], reason: 'not twice, not as a missing volume');
    expect((await store.volumes('N')).map((v) => v.fileName), ['Volume One.epub'], reason: 'the old entry is gone');
    expect(source.takeRemapped('N'), {
      'N/Vol 1.epub|OEBPS/c0.xhtml': 'N/Volume One.epub|OEBPS/c0.xhtml',
      'N/Vol 1.epub|OEBPS/c1.xhtml': 'N/Volume One.epub|OEBPS/c1.xhtml',
    });
    expect(source.takeChanged('N'), isEmpty);
  });

  test('a copy under another name while the original is still there is just another volume', () async {
    final f = vol('Vol 1.epub', ['A']);
    await source.parseNovel(localFolderId, 'N');
    f.copySync('${root.path}/N/Vol 1 copy.epub');
    final novel = await source.parseNovel(localFolderId, 'N');
    expect(novel.chapters.map((c) => c.page).toSet(), {'Vol 1', 'Vol 1 copy'});
    expect(source.takeRemapped('N'), isEmpty);
  });

  test('a book rebuilt with other internal names: its chapters are matched by title, else by position', () async {
    vol('Vol 1.epub', ['Prologue', 'Chapter 1', 'Chapter 2']);
    await source.parseNovel(localFolderId, 'N');
    File('${root.path}/N/Vol 1.epub').writeAsBytesSync(buildEpub(
      docs: [for (var i = 0; i < 3; i++) Doc('part$i.xhtml', '<p>text $i</p>')],
      toc: tocOf([('Prologue', 'part0.xhtml'), ('Chapter 1', 'part1.xhtml'), ('Chapter 2', 'part2.xhtml')]),
    ));
    await source.parseNovel(localFolderId, 'N');
    expect(source.takeRemapped('N'), {
      'N/Vol 1.epub|OEBPS/c0.xhtml': 'N/Vol 1.epub|OEBPS/part0.xhtml',
      'N/Vol 1.epub|OEBPS/c1.xhtml': 'N/Vol 1.epub|OEBPS/part1.xhtml',
      'N/Vol 1.epub|OEBPS/c2.xhtml': 'N/Vol 1.epub|OEBPS/part2.xhtml',
    });
    expect(source.takeChanged('N'), {'Vol 1.epub'});

    File('${root.path}/N/Vol 1.epub').writeAsBytesSync(buildEpub(
      docs: [for (var i = 0; i < 3; i++) Doc('q$i.xhtml', '<p>again $i</p>')],
      toc: tocOf([('Prologue', 'q0.xhtml'), ('Ch. 1', 'q1.xhtml'), ('Ch. 2', 'q2.xhtml')]), // retitled
    ));
    await source.parseNovel(localFolderId, 'N');
    expect(source.takeRemapped('N').values.map((v) => v.split('|').last), ['OEBPS/q0.xhtml', 'OEBPS/q1.xhtml', 'OEBPS/q2.xhtml'], reason: 'the retitled ones paired by position');
  });

  test('chapter matching: repeated titles pair up in order; different counts without matching titles are not guessed', () {
    EpubSummary book(List<(String, String)> ch) =>
        EpubSummary(creators: const [], seriesIndex: null, coverPath: null, chapters: [for (final (t, k) in ch) (title: t, key: k)]);
    expect(
      BookFolderSource.chapterKeyMapping(book([('Intermission', 'a'), ('Intermission', 'b'), ('End', 'c')]), book([('Intermission', 'x'), ('Intermission', 'y'), ('End', 'z')])),
      {'a': 'x', 'b': 'y', 'c': 'z'},
    );
    expect(BookFolderSource.chapterKeyMapping(book([('One', 'a'), ('Two', 'b')]), book([('Uno', 'x'), ('Dos', 'y'), ('Tres', 'z')])), isEmpty, reason: '2 lost, 3 new: no safe guess');
    expect(BookFolderSource.chapterKeyMapping(book([('One', 'a'), ('Two', 'b')]), book([('One', 'a'), ('Two', 'b')])), isEmpty, reason: 'nothing moved');
  });

  test('a folder with every file gone still lists its chapters', () async {
    final f = vol('Vol 1.epub', ['One']);
    await source.parseNovel(localFolderId, 'N');
    f.deleteSync();
    expect((await source.parseNovel(localFolderId, 'N')).chapters.map((c) => c.name), ['One']);
  });

  test('when the folder gives neither size nor time, every read hashes; a changed file is still noticed', () async {
    make(hide: true);
    vol('Vol 1.epub', ['A']);
    await source.parseNovel(localFolderId, 'N');
    access.streams = access.ranges = 0;
    await source.parseNovel(localFolderId, 'N');
    expect((access.streams, access.ranges), (1, 0), reason: 'nothing to compare, so hashed, but not parsed');
    vol('Vol 1.epub', ['A', 'B']);
    expect((await source.parseNovel(localFolderId, 'N')).chapters.length, 2);
    expect(source.takeChanged('N'), {'Vol 1.epub'});
  });

  test('a file that cannot be read now (half copied) keeps what was known; a brand-new unreadable one is skipped', () async {
    final f = vol('Vol 1.epub', ['A']);
    await source.parseNovel(localFolderId, 'N');
    f.writeAsBytesSync(List.filled(300, 9)); // damaged
    expect((await source.parseNovel(localFolderId, 'N')).chapters.map((c) => c.name), ['A']);
    expect(source.takeChanged('N'), isEmpty, reason: 'nothing was read successfully');
  });

  test('a file that cannot be read is named in the warnings, with the reason; one that read fine is not', () async {
    final warnings = <String>[];
    vol('Good.epub', ['A']);
    File('${root.path}/N/Broken.epub').writeAsBytesSync(List.filled(300, 9));
    source = BookFolderSource(access: access, settings: () async => BookFolderSettings(enabled: true, folderId: root.path, display: root.path), store: store, onWarn: warnings.add);
    await source.parseNovel(localFolderId, 'N');
    expect(warnings, hasLength(1));
    expect(warnings.single, allOf(contains('Broken.epub'), contains('could not be read')));
  });

  test('a read that stalls is given up instead of holding the refresh forever; what was known is kept', () async {
    final f = vol('Vol 1.epub', ['A']);
    await source.parseNovel(localFolderId, 'N');
    f.writeAsBytesSync(buildEpub(docs: [Doc('c0.xhtml', '<p>B</p>')], toc: tocOf([('B', 'c0.xhtml')]))); // changed, so it is read again
    final warnings = <String>[];
    source = BookFolderSource(
      access: _Stalling(),
      settings: () async => BookFolderSettings(enabled: true, folderId: root.path, display: root.path),
      store: store,
      onWarn: warnings.add,
      stallTimeout: const Duration(milliseconds: 100),
    );
    final novel = await source.parseNovel(localFolderId, 'N').timeout(const Duration(seconds: 10));
    expect(novel.chapters.map((c) => c.name), ['A']);
    expect(warnings.single, contains('No data'));
  });

  test("the size kept for a file is what was read, not what the listing said", () async {
    vol('Vol 1.epub', ['A']);
    final real = File('${root.path}/N/Vol 1.epub').lengthSync();
    final lying = _Lying(real + 50);
    source = BookFolderSource(access: lying, settings: () async => BookFolderSettings(enabled: true, folderId: root.path, display: root.path), store: store);
    await source.parseNovel(localFolderId, 'N');
    expect((await store.volumes('N')).single.size, real);
  });

  test('reading a chapter uses the saved structure, and notices a file that changed since the last scan', () async {
    vol('Vol 1.epub', ['A']);
    final path = (await source.parseNovel(localFolderId, 'N')).chapters.single.path;
    access.ranges = 0;
    await source.parseChapter(localFolderId, path);
    expect(access.ranges, lessThan(12), reason: 'the zip index and the chapter, not a parse of the whole book');
    File('${root.path}/N/Vol 1.epub').writeAsBytesSync(
        buildEpub(docs: [Doc('z.xhtml', '<p>Z</p>')], toc: tocOf([('Z', 'z.xhtml')]))); // a different book now: other documents
    await expectLater(source.parseChapter(localFolderId, path), throwsA(predicate((e) => e.toString().contains('no longer in'))));
    expect(source.takeChanged('N'), {'Vol 1.epub'});
  });
}
