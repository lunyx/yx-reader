import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/book_folders/epub.dart';
import 'package:yx_reader/book_folders/zip_reader.dart';

import 'support/epub_builder.dart';

String text(String html) => html.replaceAll(RegExp(r'<[^>]*>'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

Future<EpubBook> open(List<int> bytes) => EpubBook.open(MemoryRangeSource(Uint8List.fromList(bytes)));

// A PNG header for a 2 x 4 image.
final png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52, 0, 0, 0, 2, 0, 0, 0, 4, 8, 6, 0, 0, 0];

void main() {
  String ref(String path) => 'img://$path';

  test('chapters follow the nav table of contents, one document each', () async {
    final book = await open(buildEpub(
      docs: [
        Doc('ch1.xhtml', '<h1>One</h1><p>First text.</p>'),
        Doc('ch2.xhtml', '<h1>Two</h1><p>Second text.</p>'),
        Doc('ch3.xhtml', '<h1>Three</h1><p>Third text.</p>'),
      ],
      toc: tocOf([('Chapter One', 'ch1.xhtml'), ('Chapter Two', 'ch2.xhtml'), ('Chapter Three', 'ch3.xhtml')]),
      title: 'Vol 1',
      creator: 'Maruyama',
    ));
    expect(book.title, 'Vol 1');
    expect(book.creators, ['Maruyama']);
    expect(book.chapters.map((c) => c.title), ['Chapter One', 'Chapter Two', 'Chapter Three']);
    expect(book.chapters.map((c) => c.key), ['OEBPS/ch1.xhtml', 'OEBPS/ch2.xhtml', 'OEBPS/ch3.xhtml']);
    expect(text(await book.chapterHtml(book.chapters[1], imageRef: ref)), 'Two Second text.', reason: 'a heading that differs from the table-of-contents title stays');
  });

  test('several chapters in one document are cut at their fragments, with nothing repeated or lost', () async {
    final book = await open(buildEpub(
      docs: [
        Doc('book.xhtml',
            '<div><h2 id="a">A</h2><p>alpha one</p><p>alpha two</p></div><div id="wrap"><h2 id="b">B</h2><p>beta one</p></div><h2 id="c">C</h2><p>gamma one</p>'),
      ],
      toc: tocOf([('A', 'book.xhtml#a'), ('B', 'book.xhtml#b'), ('C', 'book.xhtml#c')]),
    ));
    expect(book.chapters.map((c) => c.key), ['OEBPS/book.xhtml#a', 'OEBPS/book.xhtml#b', 'OEBPS/book.xhtml#c']);
    expect(text(await book.chapterHtml(book.chapters[0], imageRef: ref)), 'alpha one alpha two');
    expect(text(await book.chapterHtml(book.chapters[1], imageRef: ref)), 'beta one');
    expect(text(await book.chapterHtml(book.chapters[2], imageRef: ref)), 'gamma one');
  });

  test('a chapter spread over several documents is joined, up to the next table-of-contents entry', () async {
    final book = await open(buildEpub(
      docs: [
        Doc('a.xhtml', '<p>one, part 1</p>'),
        Doc('b.xhtml', '<p>one, part 2</p>'),
        Doc('c.xhtml', '<p>two</p>'),
      ],
      toc: tocOf([('One', 'a.xhtml'), ('Two', 'c.xhtml')]),
    ));
    expect(book.chapters.length, 2);
    expect(text(await book.chapterHtml(book.chapters[0], imageRef: ref)), 'one, part 1 one, part 2');
    expect(text(await book.chapterHtml(book.chapters[1], imageRef: ref)), 'two');
  });

  test('an EPUB 2 NCX is used; a volume heading with chapters under it is not a chapter of its own', () async {
    final book = await open(buildEpub(
      docs: [Doc('v.xhtml', '<p>volume title page</p>'), Doc('c1.xhtml', '<p>chapter one</p>'), Doc('c2.xhtml', '<p>chapter two</p>')],
      ncx: true,
      toc: [
        (title: 'Volume 1', href: 'c1.xhtml', children: [(title: 'Ch 1', href: 'c1.xhtml'), (title: 'Ch 2', href: 'c2.xhtml')]),
      ],
    ));
    expect(book.chapters.map((c) => c.title), ['Ch 1', 'Ch 2']);
  });

  test('without a table of contents each document is a chapter, titled by its heading', () async {
    final book = await open(buildEpub(docs: [Doc('a.xhtml', '<h1>Prologue</h1><p>x</p>'), Doc('b.xhtml', '<p>no heading</p>')]));
    expect(book.chapters.map((c) => c.title), ['Prologue', 'Part 2']);
  });

  test('illustration-only documents are not chapters: their images go to the next chapter (the cover is left out), trailing ones to the last', () async {
    final book = await open(buildEpub(
      docs: [
        Doc('cover.xhtml', '<div><img src="images/cover.png" alt=""/></div>'),
        Doc('ill1.xhtml', '<div><img src="images/color1.png"/></div>'),
        Doc('ch1.xhtml', '<p>text one <img src="images/inline.png"/> more</p>'),
        Doc('mid.xhtml', '<div><img src="images/color2.png"/></div>'),
        Doc('ch2.xhtml', '<p>text two</p>'),
        Doc('end.xhtml', '<div><img src="images/color3.png"/></div>'),
      ],
      toc: tocOf([('Cover', 'cover.xhtml'), ('Illustrations', 'ill1.xhtml'), ('One', 'ch1.xhtml'), ('Plate', 'mid.xhtml'), ('Two', 'ch2.xhtml'), ('Afterword plates', 'end.xhtml')]),
      images: {'images/cover.png': [1], 'images/color1.png': png, 'images/inline.png': [3], 'images/color2.png': [4], 'images/color3.png': [5]},
      coverImage: 'images/cover.png',
    ));
    expect(book.coverPath, 'OEBPS/images/cover.png');
    expect(book.chapters.map((c) => c.title), ['One', 'Two']);
    final one = await book.chapterHtml(book.chapters[0], imageRef: ref);
    expect(one, isNot(contains('cover.png')));
    expect(one.indexOf('img://OEBPS/images/color1.png'), lessThan(one.indexOf('text one')), reason: 'the illustration page comes first');
    expect(one, contains('img://OEBPS/images/inline.png'), reason: 'an image inside the text stays in place');
    expect(one, contains('width="2" height="4"'), reason: 'the size comes from the image file, so its space is known before it loads');
    final two = await book.chapterHtml(book.chapters[1], imageRef: ref);
    expect(two.indexOf('img://OEBPS/images/color2.png'), lessThan(two.indexOf('text two')), reason: 'a plate before a chapter joins it');
    expect(two.indexOf('img://OEBPS/images/color3.png'), greaterThan(two.indexOf('text two')), reason: 'trailing plates go to the end');
  });

  test('series position from calibre or EPUB 3; percent-encoded names and an OPF in a subfolder', () async {
    final a = await open(buildEpub(docs: [Doc('c.xhtml', '<p>x</p>')], calibreIndex: '2.0'));
    expect(a.seriesIndex, 2.0);
    final b = await open(buildEpub(docs: [Doc('c.xhtml', '<p>x</p>')], groupPosition: '10'));
    expect(b.seriesIndex, 10.0);
    final c = await open(buildEpub(
      docs: [Doc('text/第 1 章.xhtml', '<p>こんにちは</p>')],
      toc: tocOf([('第1章', 'text/%E7%AC%AC%201%20%E7%AB%A0.xhtml')]),
      opfDir: 'item/',
    ));
    expect(c.chapters.single.key, 'item/text/第 1 章.xhtml');
    expect(text(await c.chapterHtml(c.chapters.single, imageRef: ref)), 'こんにちは');
  });

  test('a zip that is not an EPUB, or has nothing to read, says so', () async {
    await expectLater(open(buildEpub(docs: [Doc('a.xhtml', '<img src="x.png"/>')])), throwsA(isA<EpubFormatError>()), reason: 'no text at all');
    await expectLater(open(List.filled(500, 1)), throwsA(isA<ZipFormatError>()));
  });

  test('documents are listed in reading order, and the book can find one by chapter key or zip path', () async {
    final book = await open(buildEpub(
      docs: [Doc('a.xhtml', '<p>${'alpha ' * 20}</p>'), Doc('b.xhtml', '<p>${'beta ' * 20}</p>')],
      toc: tocOf([('A', 'a.xhtml'), ('B', 'b.xhtml')]),
    ));
    expect(book.documentCount, 2);
    expect(book.documentPath(1), 'OEBPS/b.xhtml');
    expect(book.documentIndexOf('OEBPS/b.xhtml#x'), 1);
    expect(book.documentIndexOf('OEBPS/missing.xhtml'), isNull);
    expect(book.documentIndexOfPath('OEBPS/a.xhtml'), 0);
    expect(book.hasEntry('OEBPS/a.xhtml'), isTrue);
    expect(book.hasEntry('OEBPS/nope'), isFalse);
  });

  test('a fragment at the start of the next document does not pull that document\'s pictures into the previous chapter', () async {
    // Like a book whose table of contents points at an anchor on the first line of each page, after the page's picture.
    final book = await open(buildEpub(
      docs: [
        Doc('plates.xhtml', '<p id="top"><img src="images/p1.png"/></p><p><img src="images/p2.png"/></p>'),
        Doc('ch.xhtml', '<p id="top">${'The young master looked at the ancient sect and smiled. ' * 3}</p><img src="images/in.png"/>'),
      ],
      toc: tocOf([('Color Inserts', 'plates.xhtml#top'), ('Prologue', 'ch.xhtml#top')]),
      images: {'images/p1.png': png, 'images/p2.png': png, 'images/in.png': png},
    ));
    expect(book.chapters.map((c) => c.title), ['Prologue']);
    final html = await book.chapterHtml(book.chapters.single, imageRef: ref);
    final shown = RegExp(r'img://[^"]+').allMatches(html).map((m) => m[0]).toList();
    expect(shown.toSet().length, shown.length, reason: 'no picture twice: $shown');
    expect(shown, ['img://OEBPS/images/p1.png', 'img://OEBPS/images/p2.png', 'img://OEBPS/images/in.png'], reason: 'the plate pictures once each, then the chapter\'s own');
  });

  group('real-world books', () {
    String body(String title) => '<p>${'The young master looked at the ancient sect and smiled as the elders trembled. ' * 3}</p>';

    test('a title the book repeats at the top of a chapter is dropped (headings, divs, split over lines), unless it is all there is', () async {
      final book = await open(buildEpub(
        docs: [
          Doc('a.xhtml', '<div class="n">322</div><h1>Echoes and Accusations</h1>${body('a')}'),
          Doc('b.xhtml', '<p><span>Chapter 1:<br/>Is This Another World?</span></p><p>&#160;</p>${body('b')}'),
          Doc('c.xhtml', '<p>Interlude</p>'),
          Doc('d.xhtml', '<h2>Different heading</h2>${body('d')}'),
        ],
        toc: tocOf([('322. Echoes and Accusations', 'a.xhtml'), ('Chapter 1: Is This Another World?', 'b.xhtml'), ('Interlude', 'c.xhtml'), ('The Real Title', 'd.xhtml')]),
      ));
      String firstWords(String html) => text(html.replaceAll('&nbsp;', ' ')).split(' ').take(2).join(' ');
      expect(firstWords(await book.chapterHtml(book.chapters[0], imageRef: ref)), 'The young');
      expect(firstWords(await book.chapterHtml(book.chapters[1], imageRef: ref)), 'The young');
      expect(text(await book.chapterHtml(book.chapters[2], imageRef: ref)), 'Interlude', reason: 'a chapter that is only its title keeps it');
      expect(firstWords(await book.chapterHtml(book.chapters[3], imageRef: ref)), 'Different heading');
    });

    test('front and back matter is not chapters: title pages, contents, copyright, newsletters, ads for other books; short chapters in the middle stay', () async {
      final book = await open(buildEpub(
        docs: [
          Doc('title.xhtml', '<h1>The Book</h1><p>Book 9</p>'),
          Doc('toc.xhtml', '<h1>Contents</h1>${'<p><a href="c1.xhtml">1. A chapter</a></p>' * 10}'),
          Doc('half.xhtml', '<h1>The Book</h1>'),
          Doc('plates.xhtml', '<div><img src="images/plate.png"/></div>'),
          Doc('c1.xhtml', '<h1>1</h1>${body('1')}'),
          Doc('mid.xhtml', '<p>A short interlude.</p>'),
          Doc('c2.xhtml', body('2')),
          Doc('news.xhtml', '<h1>Newsletter</h1><p>Sign up for our newsletter to hear about new releases and more.</p><img src="images/ad.png"/>'),
          Doc('also.xhtml', '<h1>Also by the author</h1><p>Another series, with a long description of the other books.</p>'),
        ],
        toc: tocOf([
          ('Title Page', 'title.xhtml'), ('Contents', 'toc.xhtml'), ('The Book', 'half.xhtml'), ('Plates', 'plates.xhtml'),
          ('1. One', 'c1.xhtml'), ('Interlude', 'mid.xhtml'), ('2. Two', 'c2.xhtml'), ('Newsletter', 'news.xhtml'), ('Also by Me', 'also.xhtml'),
        ]),
        images: {'images/plate.png': png, 'images/ad.png': png},
      ));
      expect(book.chapters.map((c) => c.title), ['1. One', 'Interlude', '2. Two']);
      final one = await book.chapterHtml(book.chapters[0], imageRef: ref);
      expect(one, contains('img://OEBPS/images/plate.png'), reason: 'the plates page goes to the first chapter');
      expect(await book.chapterHtml(book.chapters[2], imageRef: ref), isNot(contains('ad.png')), reason: 'the ad\'s picture is not carried');
    });

    test('a book where every page is short still opens: pages with any text are kept', () async {
      final book = await open(buildEpub(
        docs: [Doc('a.xhtml', '<p>Tiny.</p>'), Doc('b.xhtml', '<p>Also tiny.</p>')],
        toc: tocOf([('Contents', 'a.xhtml'), ('Chapter', 'b.xhtml')]),
      ));
      expect(book.chapters.length, 2);
    });
  });

  group('analyzeEpub (the background half of reading a file)', () {
    test('gives the hash of the bytes and the book; with the hash it already knows it gives no book', () async {
      final bytes = buildEpub(docs: [Doc('a.xhtml', '<p>${'alpha ' * 30}</p>')], toc: tocOf([('A', 'a.xhtml')]));
      final first = await analyzeEpub(Uint8List.fromList(bytes));
      expect(first.hash, sha256.convert(bytes).toString());
      expect((first.book!['chapters'] as List).length, 1);
      expect(first.book!['spine'], ['OEBPS/a.xhtml']);
      final again = await analyzeEpub(Uint8List.fromList(bytes), unchangedHash: first.hash);
      expect(again.hash, first.hash);
      expect(again.book, isNull);
      // Same result from another isolate, as the app runs it.
      final remote = await Isolate.run(() => analyzeEpub(Uint8List.fromList(bytes)));
      expect(remote.hash, first.hash);
      expect(remote.book!['chapters'], first.book!['chapters']);
    });

    test('not a book: it throws, whichever isolate', () async {
      await expectLater(analyzeEpub(Uint8List.fromList(List.filled(300, 9))), throwsA(isA<ZipFormatError>()));
      await expectLater(Isolate.run(() => analyzeEpub(Uint8List.fromList(List.filled(300, 9)))), throwsA(isA<ZipFormatError>()));
    });
  });
}
