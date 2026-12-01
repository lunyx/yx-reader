import 'dart:convert';
import 'dart:io';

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
