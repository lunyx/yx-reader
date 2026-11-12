// The Local source reading real EPUB files from a real folder.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/local/folder_access.dart';
import 'package:yx_reader/local/local_source.dart';

import 'support/epub_builder.dart';

void main() {
  serviceTests();
  late Directory root;
  late LocalSource source;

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
    source = LocalSource(
      access: FileSystemFolderAccess(),
      settings: () async => LocalSettings(enabled: true, folderId: root.path, display: root.path),
    );
  });

  test('a novel is its folder: volumes are sections named by file, in natural file order; chapters keep their book order', () async {
    await epub('Overlord', 'Vol 10.epub', chapters: ['Ten A']);
    await epub('Overlord', 'Vol 2.epub', chapters: ['Two A', 'Two B']);
    await epub('Overlord', 'Vol 1.epub', chapters: ['One A']);
    File('${root.path}/Overlord/cover.jpg').writeAsBytesSync([1, 2, 3]);
    File('${root.path}/Overlord/notes.txt').writeAsStringSync('not a book');

    final novel = await source.parseNovel(localPluginId, 'Overlord');
    expect(novel.name, 'Overlord');
    expect(novel.author, 'Author A');
    expect(novel.chapters.map((c) => (c.page, c.name)), [('Vol 1', 'One A'), ('Vol 2', 'Two A'), ('Vol 2', 'Two B'), ('Vol 10', 'Ten A')]);
    expect(novel.chapters.first.path, 'Overlord/Vol 1.epub|OEBPS/c0.xhtml');
  });

  test("the books' own series order wins over file names when every volume gives one", () async {
    await epub('Series', 'a.epub', index: '2', chapters: ['Second']);
    await epub('Series', 'b.epub', index: '1', chapters: ['First']);
    final novel = await source.parseNovel(localPluginId, 'Series');
    expect(novel.chapters.map((c) => c.name), ['First', 'Second']);
  });

  test('a chapter is read from its file by the path in the list', () async {
    await epub('Overlord', 'Vol 1.epub', chapters: ['One A', 'One B']);
    final novel = await source.parseNovel(localPluginId, 'Overlord');
    final html = await source.parseChapter(localPluginId, novel.chapters[1].path);
    expect(html, contains('One B of Vol 1.epub'));
    expect(html, isNot(contains('One A')));
  });

  test('a damaged file does not hide the others; a folder with nothing readable, or a missing one, says so', () async {
    await epub('Mixed', 'Good.epub', chapters: ['Fine']);
    File('${root.path}/Mixed/Broken.epub').writeAsBytesSync(List.filled(300, 9));
    expect((await source.parseNovel(localPluginId, 'Mixed')).chapters.map((c) => c.name), ['Fine']);

    Directory('${root.path}/Empty').createSync();
    await expectLater(source.parseNovel(localPluginId, 'Empty'), throwsA(isA<LocalFolderUnavailable>()));
    Directory('${root.path}/OnlyBroken').createSync();
    File('${root.path}/OnlyBroken/Bad.epub').writeAsBytesSync(List.filled(300, 9));
    await expectLater(source.parseNovel(localPluginId, 'OnlyBroken'), throwsA(isA<FormatException>()));
    await expectLater(source.parseNovel(localPluginId, 'Gone'), throwsA(predicate((e) => e.toString().contains('not in the Local folder')))); 
  });

  test('a chapter whose file changed or was removed says so', () async {
    await epub('Overlord', 'Vol 1.epub', chapters: ['One A']);
    final path = (await source.parseNovel(localPluginId, 'Overlord')).chapters.single.path;
    // The same file name, a different book (other documents): the old place is gone.
    File('${root.path}/Overlord/Vol 1.epub').writeAsBytesSync(
        buildEpub(docs: [Doc('new.xhtml', '<p>Rewritten</p>')], toc: tocOf([('Rewritten', 'new.xhtml')])));
    await expectLater(source.parseChapter(localPluginId, path), throwsA(predicate((e) => e.toString().contains('no longer in'))));
    File('${root.path}/Overlord/Vol 1.epub').deleteSync();
    await expectLater(source.parseChapter(localPluginId, path), throwsA(predicate((e) => e.toString().contains('not in the folder'))));
  });

  test('images in a chapter point at their place in the book', () async {
    final dir = Directory('${root.path}/Pics')..createSync();
    File('${dir.path}/Vol 1.epub').writeAsBytesSync(buildEpub(
      docs: [Doc('c.xhtml', '<p>text <img src="images/a.png"/></p>')],
      toc: tocOf([('One', 'c.xhtml')]),
      images: {'images/a.png': [1, 2, 3]},
    ));
    final novel = await source.parseNovel(localPluginId, 'Pics');
    final html = await source.parseChapter(localPluginId, novel.chapters.single.path);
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
    final novel = await source.parseNovel(localPluginId, 'Covered');
    expect(novel.cover, 'epub-image:Covered/Vol 1.epub|OEBPS/images/cover.png');
    expect(await source.imageBytes(novel.cover!), [7, 7]);
    await expectLater(source.imageBytes('http://x/y.png'), throwsFormatException);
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
    await services.local.enable();
  });
  tearDown(() async {
    await services.dispose();
    root.deleteSync(recursive: true);
    data.deleteSync(recursive: true);
  });

  test('a local novel is added like any: its volumes become sections in order, and chapters read from the files', () async {
    expect((await services.sources.popularNovels(localPluginId, 1)).map((n) => n.name), ['Overlord']);
    final id = await services.novels.openNovel(localPluginId, 'Overlord');
    final list = await services.db.libraryDao.watchChapters(id).first;
    expect(list.map((c) => (c.chapter.section, c.chapter.name)), [('Vol 1', 'One A'), ('Vol 1', 'One B'), ('Vol 2', 'Two A'), ('Vol 2', 'Two B')]);
    final novel = (await services.db.libraryDao.novelById(id))!;
    expect(await services.novels.chapterHtml(novel, list[2].chapter.path), contains('Two first'));
    // Opened again: the stored list is used, in the same order.
    expect(await services.novels.openNovel(localPluginId, 'Overlord'), id);
    expect((await services.db.libraryDao.watchChapters(id).first).map((c) => c.chapter.name), ['One A', 'One B', 'Two A', 'Two B']);
  });

  test('a downloaded local chapter is read from the app, not the file', () async {
    final id = await services.novels.openNovel(localPluginId, 'Overlord');
    final novel = (await services.db.libraryDao.novelById(id))!;
    final first = (await services.db.libraryDao.watchChapters(id).first).first.chapter.path;
    expect(await services.novels.downloadChapter(novel, first), isTrue);
    File('${root.path}/Overlord/Vol 1.epub').deleteSync(); // the file is gone
    expect(await services.novels.chapterHtml(novel, first), contains('One first'));
  });
}
