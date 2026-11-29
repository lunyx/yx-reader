// Book folders on a WebDAV server, against a small server run in the test
// (see docs/architecture/book-folders.md).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/local/local_source.dart';
import 'package:yx_reader/local/webdav_folder_access.dart';

import 'support/epub_builder.dart';

/// How the server words its listings: nginx's dav-ext (prefixed `D:`,
/// relative hrefs) or Apache mod_dav (default namespace, absolute URLs, a
/// 404 propstat for properties it lacks, folders without a trailing slash).
enum Style { nginx, apache }

/// A read-only WebDAV server over a real folder.
class FakeDav {
  FakeDav(this.dir, {this.style = Style.nginx, this.ranges = true, this.user, this.password});
  final Directory dir;
  final Style style;
  final bool ranges;
  final String? user;
  final String? password;
  late HttpServer _server;
  final requests = <String>[];
  final authHeaders = <String?>[];

  Uri get root => Uri.parse('http://127.0.0.1:${_server.port}/books/');

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server.listen(_handle);
  }

  Future<void> stop() => _server.close(force: true);

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    final auth = req.headers.value(HttpHeaders.authorizationHeader);
    requests.add('${req.method} ${Uri.decodeComponent(req.uri.path)}${req.headers.value('range') == null ? '' : ' ${req.headers.value('range')}'}');
    authHeaders.add(auth);
    await req.drain<void>();
    if (user != null && auth != 'Basic ${base64.encode(utf8.encode('$user:$password'))}') {
      res.statusCode = 401;
      res.headers.set('WWW-Authenticate', 'Basic realm="Books"');
      return res.close();
    }
    final path = Uri.decodeComponent(req.uri.path);
    if (!path.startsWith('/books/') && path != '/books') {
      res.statusCode = 404;
      return res.close();
    }
    final rel = path.length <= '/books/'.length ? '' : path.substring('/books/'.length);
    final fsPath = rel.isEmpty ? dir.path : '${dir.path}/$rel';
    final type = FileSystemEntity.typeSync(fsPath);
    if (type == FileSystemEntityType.notFound) {
      res.statusCode = 404;
      return res.close();
    }
    switch (req.method) {
      case 'PROPFIND':
        final depth = req.headers.value('depth') ?? 'infinity';
        final items = <FileSystemEntity>[type == FileSystemEntityType.directory ? Directory(fsPath) : File(fsPath)];
        if (depth == '1' && type == FileSystemEntityType.directory) items.addAll(Directory(fsPath).listSync());
        res.statusCode = 207;
        res.headers.contentType = ContentType('application', 'xml', charset: 'utf-8');
        res.write(_multistatus(items, req));
      case 'GET':
        if (type != FileSystemEntityType.file) {
          res.statusCode = 405;
          return res.close();
        }
        final bytes = File(fsPath).readAsBytesSync();
        final range = RegExp(r'bytes=(\d+)-(\d+)').firstMatch(req.headers.value('range') ?? '');
        if (range != null && ranges) {
          final start = int.parse(range[1]!);
          if (start >= bytes.length) {
            res.statusCode = 416;
            return res.close();
          }
          final end = int.parse(range[2]!).clamp(0, bytes.length - 1);
          res.statusCode = 206;
          res.headers.set('Content-Range', 'bytes $start-$end/${bytes.length}');
          res.add(bytes.sublist(start, end + 1));
        } else {
          res.add(bytes);
        }
      default:
        res.statusCode = 403;
    }
    await res.close();
  }

  String _href(FileSystemEntity e) {
    final rel = e.path == dir.path ? '' : e.path.substring(dir.path.length + 1).replaceAll(r'\', '/');
    final isDir = e is Directory;
    final encoded = '/books/${rel.split('/').where((s) => s.isNotEmpty).map(Uri.encodeComponent).join('/')}';
    final withSlash = isDir && style == Style.nginx && !encoded.endsWith('/') ? '$encoded/' : encoded;
    return style == Style.apache ? 'http://127.0.0.1:${_server.port}$withSlash' : withSlash;
  }

  String _multistatus(List<FileSystemEntity> items, HttpRequest req) {
    final b = StringBuffer('<?xml version="1.0" encoding="utf-8"?>');
    if (style == Style.nginx) {
      b.write('<D:multistatus xmlns:D="DAV:">');
      for (final e in items) {
        final stat = e.statSync();
        b.write('<D:response><D:href>${_href(e)}</D:href><D:propstat><D:prop>');
        b.write('<D:displayname>ignored</D:displayname>');
        b.write('<D:getlastmodified>${HttpDate.format(stat.modified)}</D:getlastmodified>');
        if (e is Directory) {
          b.write('<D:resourcetype><D:collection/></D:resourcetype>');
        } else {
          b.write('<D:resourcetype/><D:getcontentlength>${stat.size}</D:getcontentlength>');
        }
        b.write('</D:prop><D:status>HTTP/1.1 200 OK</D:status></D:propstat></D:response>');
      }
      b.write('</D:multistatus>');
    } else {
      b.write('<multistatus xmlns="DAV:" xmlns:lp1="DAV:">');
      for (final e in items) {
        final stat = e.statSync();
        b.write('<response><href>${_href(e)}</href><propstat><prop>');
        b.write('<lp1:getlastmodified>${HttpDate.format(stat.modified)}</lp1:getlastmodified>');
        if (e is Directory) {
          b.write('<lp1:resourcetype><lp1:collection/></lp1:resourcetype>');
        } else {
          b.write('<lp1:resourcetype/><lp1:getcontentlength>${stat.size}</lp1:getcontentlength>');
        }
        b.write('</prop><status>HTTP/1.1 200 OK</status></propstat>');
        b.write('<propstat><prop><displayname/></prop><status>HTTP/1.1 404 Not Found</status></propstat></response>');
      }
      b.write('</multistatus>');
    }
    return b.toString();
  }
}

void main() {
  late Directory dir;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('yx_webdav');
    addTearDown(() => dir.deleteSync(recursive: true));
    Directory('${dir.path}/Mushoku Tensei').createSync();
    File('${dir.path}/Mushoku Tensei/Vol 1 – Ünïcode.epub').writeAsBytesSync(List.generate(1000, (i) => i % 256));
    Directory('${dir.path}/Re Zero').createSync();
    File('${dir.path}/notes.txt').writeAsStringSync('hi');
  });

  Future<(FakeDav, WebDavFolderAccess)> serve({Style style = Style.nginx, bool ranges = true, String? user, String? password, String? login, String? loginPassword, List<String>? log}) async {
    final dav = FakeDav(dir, style: style, ranges: ranges, user: user, password: password);
    await dav.start();
    final access = WebDavFolderAccess(root: dav.root, username: login, password: loginPassword, onLog: log?.add);
    addTearDown(() async {
      access.close();
      await dav.stop();
    });
    return (dav, access);
  }

  for (final style in Style.values) {
    test('${style.name}: lists folders and files with sizes and times, names decoded, not the folder itself', () async {
      final (_, access) = await serve(style: style);
      final top = {for (final e in await access.list(access.root.toString())) e.name: e};
      expect(top.keys, unorderedEquals(['Mushoku Tensei', 'Re Zero', 'notes.txt']));
      expect(top['Mushoku Tensei']!.isDir, isTrue);
      expect(top['Mushoku Tensei']!.id, endsWith('/'), reason: 'a folder id ends with a slash, whatever the server sent');
      expect((top['notes.txt']!.isDir, top['notes.txt']!.size), (false, 2));
      expect(top['notes.txt']!.modified, isNotNull);

      final inner = (await access.list(top['Mushoku Tensei']!.id)).single;
      expect((inner.name, inner.size, inner.isDir), ('Vol 1 – Ünïcode.epub', 1000, false));
      expect(inner.modified!.difference(File('${dir.path}/Mushoku Tensei/Vol 1 – Ünïcode.epub').statSync().modified).inSeconds.abs(), lessThan(2));
      expect(await access.list(top['Re Zero']!.id), isEmpty);
    });
  }

  test('reads a byte range, fewer bytes at the end, nothing past it; the whole file as a stream', () async {
    final (dav, access) = await serve();
    final file = (await access.list('${access.root}Mushoku%20Tensei/')).single.id;
    expect(await access.readRange(file, 990, 10), List.generate(10, (i) => (990 + i) % 256));
    expect(await access.readRange(file, 995, 50), List.generate(5, (i) => (995 + i) % 256));
    expect(await access.readRange(file, 5000, 10), isEmpty);
    expect(dav.requests.where((r) => r.startsWith('GET')), ['GET /books/Mushoku Tensei/Vol 1 – Ünïcode.epub bytes=990-999', 'GET /books/Mushoku Tensei/Vol 1 – Ünïcode.epub bytes=995-1044', 'GET /books/Mushoku Tensei/Vol 1 – Ünïcode.epub bytes=5000-5009']);
    final whole = [for (final c in await access.openRead(file).toList()) ...c];
    expect(whole, List.generate(1000, (i) => i % 256));
  });

  test('a server that ignores ranges still gives the right part, and the log says so once', () async {
    final log = <String>[];
    final (_, access) = await serve(ranges: false, log: log);
    final file = '${access.root}Mushoku%20Tensei/Vol%201%20%E2%80%93%20%C3%9Cn%C3%AFcode.epub';
    expect(await access.readRange(file, 10, 5), [10, 11, 12, 13, 14]);
    expect(await access.readRange(file, 998, 10), [998 % 256, 999 % 256]);
    expect(await access.readRange(file, 2000, 10), isEmpty);
    expect(log, hasLength(1));
    expect(log.single, contains('ignores ranged reads'));
  });

  test('checking an address: fine, needs a login, wrong login, nothing there, not WebDAV, a file', () async {
    final (dav, open) = await serve();
    expect(await open.check(), WebDavStatus.ok);
    expect(await open.canOpen(open.root.toString()), isTrue);
    expect(await open.check('${open.root}Gone/'), WebDavStatus.notFound);
    expect(await open.check('${open.root}notes.txt'), WebDavStatus.notWebDav);
    expect(dav.authHeaders.whereType<String>(), isEmpty, reason: 'no login given, none sent');

    final (_, none) = await serve(user: 'reader', password: 'secret');
    expect(await none.check(), WebDavStatus.unauthorized);
    expect(await none.canOpen(none.root.toString()), isFalse);
    final (_, wrong) = await serve(user: 'reader', password: 'secret', login: 'reader', loginPassword: 'nope');
    expect(await wrong.check(), WebDavStatus.unauthorized);
    final (_, right) = await serve(user: 'reader', password: 'secret', login: 'reader', loginPassword: 'secret');
    expect(await right.check(), WebDavStatus.ok);
    expect((await right.list(right.root.toString())).length, 3);

    // A plain web server that doesn't know PROPFIND.
    final web = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => web.close(force: true));
    web.listen((r) async {
      await r.drain<void>();
      r.response.statusCode = r.method == 'GET' ? 200 : 405;
      await r.response.close();
    });
    final plain = WebDavFolderAccess(root: Uri.parse('http://127.0.0.1:${web.port}/books'));
    addTearDown(plain.close);
    expect(plain.root.path, '/books/', reason: 'the root is always a folder');
    expect(await plain.check(), WebDavStatus.notWebDav);
  });

  test('a server that doesn\'t answer is unreachable, quickly; reading from it fails with a clear message', () async {
    final silent = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final held = <Socket>[];
    silent.listen(held.add); // accepts, never answers
    addTearDown(() async {
      for (final s in held) {
        s.destroy();
      }
      await silent.close();
    });
    final access = WebDavFolderAccess(root: Uri.parse('http://127.0.0.1:${silent.port}/books/'), responseTimeout: const Duration(milliseconds: 300));
    addTearDown(access.close);
    final watch = Stopwatch()..start();
    expect(await access.check(), WebDavStatus.unreachable);
    expect(watch.elapsed, lessThan(const Duration(seconds: 3)));
    await expectLater(access.list(access.root.toString()), throwsA(isA<WebDavException>().having((e) => e.message, 'message', contains('did not answer'))));
  });

  test('the login only goes to the book folder\'s own server', () async {
    final (dav, access) = await serve(user: 'reader', password: 'secret', login: 'reader', loginPassword: 'secret');
    await expectLater(access.readRange('http://example.com/books/x.epub', 0, 10), throwsA(isA<WebDavException>()));
    expect(dav.requests, isEmpty);
  });

  test('the Local source reads EPUBs from a WebDAV folder: novels, volumes, chapter text', () async {
    File('${dir.path}/Mushoku Tensei/Vol 1 – Ünïcode.epub').deleteSync();
    for (final v in ['Vol 2', 'Vol 1']) {
      File('${dir.path}/Mushoku Tensei/$v.epub').writeAsBytesSync(buildEpub(
        docs: [Doc('a.xhtml', '<p>${'Start of $v. ' * 10}</p>'), Doc('b.xhtml', '<p>${'End of $v. ' * 10}</p>')],
        toc: tocOf([('Beginning', 'a.xhtml'), ('Ending', 'b.xhtml')]),
        title: 'Mushoku Tensei $v',
      ));
    }
    final (dav, access) = await serve(style: Style.apache, login: null);
    final source = LocalSource(access: access, settings: () async => LocalSettings(enabled: true, folderId: access.root.toString(), display: access.display));
    expect((await source.popularNovels(localPluginId, 1)).map((n) => n.name), ['Mushoku Tensei', 'Re Zero']);
    final novel = await source.parseNovel(localPluginId, 'Mushoku Tensei');
    expect([for (final c in novel.chapters) '${c.page} · ${c.name}'], ['Vol 1 · Beginning', 'Vol 1 · Ending', 'Vol 2 · Beginning', 'Vol 2 · Ending']);
    final text = await source.parseChapter(localPluginId, novel.chapters[3].path);
    expect(text, contains('End of Vol 2.'));
    expect(dav.requests.where((r) => r.startsWith('PUT') || r.startsWith('DELETE')), isEmpty);
  });
}
