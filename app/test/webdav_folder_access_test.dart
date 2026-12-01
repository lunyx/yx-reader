// Book folders on a WebDAV server, against a small server run in the test
// (see docs/architecture/book-folders.md).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/book_folders/book_folders.dart';
import 'package:yx_reader/book_folders/book_folder_source.dart';
import 'package:yx_reader/book_folders/webdav_folder_access.dart';

import 'support/epub_builder.dart';
import 'support/fake_dav.dart';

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

  test('a connection that breaks partway through an answer counts as unreachable, not as an error', () async {
    // Sends the headers and part of the body, then drops the connection.
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((socket) {
      var answered = false;
      socket.listen((data) {
        if (answered) return; // the rest of the request
        answered = true;
        final request = String.fromCharCodes(data).toLowerCase();
        // bytes=0-9 gets a ranged answer; any other range is ignored (the whole file), as some servers do.
        final status = request.startsWith('propfind') ? '207 Multi-Status' : request.contains('range: bytes=0-9\r') ? '206 Partial Content' : '200 OK';
        socket.add('HTTP/1.1 $status\r\nContent-Length: 1000\r\n\r\n<?xml version="1.0"?><D:multistatus'.codeUnits);
        socket.flush().then((_) => socket.destroy());
      }, onError: (_) {});
    });
    addTearDown(server.close);
    final access = WebDavFolderAccess(root: Uri.parse('http://127.0.0.1:${server.port}/books/'));
    addTearDown(access.close);
    final file = '${access.root}a.epub';
    expect(await access.check(), WebDavStatus.unreachable);
    await expectLater(access.list(access.root.toString()), throwsA(isA<WebDavException>()));
    await expectLater(access.readRange(file, 0, 10), throwsA(isA<WebDavException>()));
    await expectLater(access.readRange(file, 100, 500), throwsA(isA<WebDavException>()), reason: 'a server that ignores ranges');
    await expectLater(access.openRead(file).drain<void>(), throwsA(isA<WebDavException>()));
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
    final source = BookFolderSource(access: access, settings: () async => BookFolderSettings(enabled: true, folderId: access.root.toString(), display: access.display));
    expect((await source.popularNovels(localFolderId, 1)).map((n) => n.name), ['Mushoku Tensei', 'Re Zero']);
    final novel = await source.parseNovel(localFolderId, 'Mushoku Tensei');
    expect([for (final c in novel.chapters) '${c.page} · ${c.name}'], ['Vol 1 · Beginning', 'Vol 1 · Ending', 'Vol 2 · Beginning', 'Vol 2 · Ending']);
    final text = await source.parseChapter(localFolderId, novel.chapters[3].path);
    expect(text, contains('End of Vol 2.'));
    expect(dav.requests.where((r) => r.startsWith('PUT') || r.startsWith('DELETE')), isEmpty);
  });

  test('a WebDAV folder end to end (the app over an in-test server): wrong password not saved, right one kept outside the database', () async {
    final dir = await Directory.systemTemp.createTemp('yx_local_dav');
    final root = await Directory.systemTemp.createTemp('yx_dav_root');
    addTearDown(() async {
      await dir.delete(recursive: true);
      await root.delete(recursive: true);
    });
    await Directory('${root.path}/Mushoku Tensei').create();
    final dav = FakeDav(root, user: 'reader', password: 'secret');
    await dav.start();
    addTearDown(dav.stop);
    final secrets = MemorySecretStore();
    // The in-test server speaks http: let the folder use it by rewriting the address.
    WebDavFolderAccess factory(Uri u, {String? username, String? password}) =>
        WebDavFolderAccess(root: u.replace(scheme: 'http', port: dav.root.port, host: '127.0.0.1'), username: username, password: password);
    final services = await AppServices.create(
        db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false,  secrets: secrets, webDav: factory);
    addTearDown(services.dispose);
    final f = services.bookFolders;

    final wrong = await f.addWebDav('NAS', 'https://nas.example/books', username: 'reader', password: 'nope');
    expect((wrong.ok, wrong.status), (false, WebDavStatus.unauthorized));
    expect(wrong.message, contains('login'));
    expect(await f.all(), isEmpty);
    expect(secrets.values, isEmpty);

    final ok = await f.addWebDav('NAS', 'https://nas.example/books', username: 'reader', password: 'secret');
    expect(ok.ok, isTrue);
    final row = (await f.byId(ok.id!))!;
    expect((row.kind, row.location, row.display, row.username, row.where), (BookFolderKind.webdav, 'https://nas.example/books/', 'nas.example/books/', 'reader', 'WebDAV · nas.example/books/'));
    expect(secrets.values.values, ['secret']);
    final dbText = (await services.db.customSelect('SELECT * FROM book_folder').get()).map((r) => r.data.toString()).join();
    expect(dbText, isNot(contains('secret')), reason: 'the password is not in the database');
    expect((await services.sources.popularNovels(ok.id!, 1)).map((n) => n.name), ['Mushoku Tensei']);

    // Changing the login without a new password keeps the saved one.
    final edited = await f.editWebDav(ok.id!, name: 'Home NAS', address: 'https://nas.example/books/', username: 'reader');
    expect(edited.ok, isTrue);
    expect((await services.db.sourcesDao.installedPluginById(ok.id!))!.name, 'Home NAS');
    await f.delete(ok.id!);
    expect(secrets.values, isEmpty, reason: 'deleting the folder forgets its password');
  });

  test('a WebDAV folder that can\'t be reached: Browse lists the novels it last had, updates leave it out quietly, and why', () async {
    final dir = await Directory.systemTemp.createTemp('yx_dav_away');
    final root = await Directory.systemTemp.createTemp('yx_dav_root');
    addTearDown(() async {
      await dir.delete(recursive: true);
      await root.delete(recursive: true);
    });
    await Directory('${root.path}/Mushoku Tensei').create();
    File('${root.path}/Mushoku Tensei/Vol 1.epub').writeAsBytesSync(buildEpub(docs: [Doc('a.xhtml', '<p>${'Text. ' * 20}</p>')], toc: tocOf([('One', 'a.xhtml')])));
    await Directory('${root.path}/Re Zero').create();
    final dav = FakeDav(root);
    await dav.start();
    final port = dav.root.port;
    WebDavFolderAccess factory(Uri u, {String? username, String? password}) => WebDavFolderAccess(
        root: u.replace(scheme: 'http', port: port, host: '127.0.0.1'), username: username, password: password, responseTimeout: const Duration(milliseconds: 500));
    final services = await AppServices.create(
        db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false, secrets: MemorySecretStore(), webDav: factory);
    addTearDown(services.dispose);
    final f = services.bookFolders;
    final id = (await f.addWebDav('NAS', 'https://nas.example/books/')).id!;
    await services.sources.parseNovel(id, 'Mushoku Tensei'); // read once, at home
    expect(await f.serverUnavailable(id), isNull);
    expect(await f.updateSkipReason(id, online: true, metered: false), isNull, reason: 'at home on Wi-Fi: checked');
    expect(await f.updateSkipReason(id, online: true, metered: true), contains('mobile data'));
    expect(await f.updateSkipReason(id, online: false, metered: false), 'no network');

    await dav.stop(); // away from home
    expect(await f.serverUnavailable(id), contains('"NAS" can\'t be reached'));
    expect(await f.serverUnavailable(id, online: false), contains('No network'));
    expect(await f.updateSkipReason(id, online: true, metered: false), "can't be reached");
    expect((await services.sources.popularNovels(id, 1)).map((n) => n.name), ['Mushoku Tensei'], reason: 'the novels it had, read before');
    await expectLater(services.sources.parseNovel(id, 'Mushoku Tensei'), throwsA(isA<BookFolderUnavailable>()));
    final device = (await services.db.sourcesDao.bookFolders()).where((r) => r.kind == 'device');
    expect(device, isEmpty);
  });
}
