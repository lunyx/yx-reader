import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/book_folders/epub.dart';
import 'package:yx_reader/book_folders/epub_server.dart';
import 'package:yx_reader/book_folders/zip_reader.dart';

import 'support/epub_builder.dart';

void main() {
  late EpubServer server;
  late HttpClient client;
  final random = Random(3);
  final bigImage = List.generate(3 * 1024 * 1024, (_) => random.nextInt(256));

  setUp(() async {
    final bytes = buildEpub(
      docs: [
        Doc('text/a.xhtml', '<p>${'alpha ' * 30}</p><img src="../images/big.png" style="height:100%"/><a href="b.xhtml">next</a>', head: '<link rel="stylesheet" href="../css/main.css"/>'),
        Doc('text/b.xhtml', '<p>${'beta ' * 30}</p>'),
        Doc('text/第 3.xhtml', '<p>${'gamma ' * 30}</p>'),
      ],
      toc: tocOf([('A', 'text/a.xhtml'), ('B', 'text/b.xhtml'), ('C', 'text/第 3.xhtml')]),
      images: {'images/big.png': bigImage},
      files: {'css/main.css': utf8.encode('p{color:red}'), 'fonts/f.woff': [1, 2, 3]},
    );
    final book = await EpubBook.open(MemoryRangeSource(Uint8List.fromList(bytes)));
    server = await EpubServer.start(book);
    client = HttpClient();
  });
  tearDown(() async {
    client.close(force: true);
    await server.close();
  });

  Future<({int status, String type, List<int> body})> get(Uri url, {String method = 'GET'}) async {
    final req = await client.openUrl(method, url);
    final res = await req.close();
    final body = <int>[for (final chunk in await res.toList()) ...chunk];
    return (status: res.statusCode, type: res.headers.contentType?.mimeType ?? '', body: body);
  }

  test('pages come as the publisher made them, with the viewport and picture fix added; stylesheets, fonts and big images are served as they are', () async {
    final page = await get(server.urlOf('OEBPS/text/a.xhtml'));
    expect(page.status, 200);
    expect(page.type, 'text/html');
    final html = utf8.decode(page.body);
    expect(html, contains('<link rel="stylesheet" href="../css/main.css"/>'), reason: 'the page itself is untouched');
    expect(html, contains('name="viewport"'));
    expect(html, contains('height:auto !important'), reason: 'pictures keep their proportions');
    expect(html.indexOf('height:auto'), lessThan(html.indexOf('</head>')), reason: 'added to the head');

    final css = await get(server.urlOf('OEBPS/css/main.css'));
    expect((css.status, css.type, utf8.decode(css.body)), (200, 'text/css', 'p{color:red}'));
    final font = await get(server.urlOf('OEBPS/fonts/f.woff'));
    expect((font.status, font.type), (200, 'font/woff'));
    expect(font.body, [1, 2, 3]);
    final image = await get(server.urlOf('OEBPS/images/big.png'));
    expect((image.status, image.type, image.body.length), (200, 'image/png', bigImage.length), reason: 'no size limit, unlike a page loaded from a string');
    expect(image.body, bigImage);
  });

  test('a relative link in a page leads to the next document; names with spaces and other scripts work', () async {
    final base = server.urlOf('OEBPS/text/a.xhtml');
    expect(utf8.decode((await get(base.resolve('b.xhtml'))).body), contains('beta'));
    final odd = server.urlOf('OEBPS/text/第 3.xhtml');
    expect(utf8.decode((await get(odd)).body), contains('gamma'));
    expect(server.zipPathOf(odd.toString()), 'OEBPS/text/第 3.xhtml');
  });

  test('only this book, only reading: other paths, a wrong token, other hosts and writes are refused', () async {
    expect((await get(server.urlOf('OEBPS/missing.png'))).status, 404);
    expect((await get(Uri.parse('${server.origin.replaceFirst(RegExp(r'/[0-9a-f]{32}/$'), '/0000/')}OEBPS/text/a.xhtml'))).status, 404, reason: 'the first path segment is a secret');
    expect((await get(server.urlOf('OEBPS/text/a.xhtml'), method: 'POST')).status, 404);
    expect(server.zipPathOf('https://example.com/x'), isNull);
    expect(server.zipPathOf(server.origin.replaceFirst('127.0.0.1', 'localhost')), isNull);
    expect(server.zipPathOf('about:blank'), isNull);
  });

  test('it listens on this device only', () async {
    expect(Uri.parse(server.origin).host, '127.0.0.1');
    final url = server.urlOf('OEBPS/text/a.xhtml');
    await server.close();
    await expectLater(get(url), throwsA(isA<SocketException>()));
  });
}
