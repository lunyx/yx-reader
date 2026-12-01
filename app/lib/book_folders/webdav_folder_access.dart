import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:xml/xml.dart';

import 'folder_access.dart';

/// What checking a WebDAV address found (shown when a book folder is added).
enum WebDavStatus {
  ok,

  /// The server wants a login, or refused the one given (401, 403).
  unauthorized,

  /// Nothing at that address (404, 410).
  notFound,

  /// The server answered, but not as a WebDAV folder (no 207, or a file).
  notWebDav,

  /// No answer: offline, wrong address, server down, a certificate the
  /// device doesn't trust.
  unreachable,
}

/// A request to the server failed. [status] is the HTTP status, or null when
/// there was no answer.
class WebDavException implements Exception {
  WebDavException(this.message, {this.status});
  final String message;
  final int? status;
  @override
  String toString() => 'WebDavException: $message';
}

/// A book folder on a WebDAV server (see docs/architecture/book-folders.md).
///
/// Ids are absolute URLs; a folder's ends with `/`. Listing is a `PROPFIND`
/// with `Depth: 1`, reading a range is a `GET` with `Range`. The login, if
/// any, is HTTP Basic, sent with every request.
class WebDavFolderAccess implements FolderAccess {
  WebDavFolderAccess({
    required Uri root,
    String? username,
    String? password,
    HttpClient? client,
    this.connectTimeout = const Duration(seconds: 5),
    this.responseTimeout = const Duration(seconds: 30),
    this.onLog,
  })  : root = _asFolder(root),
        _auth = (username == null || username.isEmpty) ? null : 'Basic ${base64.encode(utf8.encode('$username:${password ?? ''}'))}',
        _client = client ?? HttpClient() {
    _client.connectionTimeout = connectTimeout;
  }

  /// The book folder's address, ending with `/`.
  final Uri root;
  final Duration connectTimeout;

  /// How long to wait for an answer, and between pieces of a body.
  final Duration responseTimeout;

  /// Things worth knowing once (a server that ignores ranges).
  final void Function(String message)? onLog;

  final String? _auth;
  final HttpClient _client;
  bool _warnedNoRanges = false;

  static Uri _asFolder(Uri u) => u.path.endsWith('/') ? u : u.replace(path: '${u.path}/');

  /// The address without a password, as shown to the user.
  String get display => displayOf(root);

  /// [root] as shown to the user: host, port if unusual, and path.
  static String displayOf(Uri root) {
    final r = _asFolder(root);
    return '${r.host}${r.hasPort && r.port != 443 && r.port != 80 ? ':${r.port}' : ''}${Uri.decodeFull(r.path)}';
  }

  /// Nothing to pick: the address is typed when the book folder is added.
  /// Returns the root, so callers that pick then store work unchanged.
  @override
  Future<PickedFolder?> pick() async => PickedFolder(id: root.toString(), display: display);

  @override
  Future<bool> canOpen(String folderId) async => await check(folderId) == WebDavStatus.ok;

  /// Whether [folderId] (default: the root) is a WebDAV folder this login can
  /// list, and if not, why.
  Future<WebDavStatus> check([String? folderId]) async {
    final url = Uri.parse(folderId ?? root.toString());
    final int status;
    final String body;
    try {
      final res = await _send('PROPFIND', url, headers: {'Depth': '0'}, body: _propfindBody);
      status = res.statusCode;
      body = utf8.decode(await _readBody(res), allowMalformed: true);
    } on WebDavException {
      return WebDavStatus.unreachable;
    }
    if (status == 401 || status == 403) return WebDavStatus.unauthorized;
    if (status == 404 || status == 410) return WebDavStatus.notFound;
    if (status != 207) return WebDavStatus.notWebDav;
    try {
      final entries = _parse(body, url);
      return entries.isNotEmpty && entries.first.isDir ? WebDavStatus.ok : WebDavStatus.notWebDav;
    } on FormatException {
      return WebDavStatus.notWebDav;
    }
  }

  @override
  Future<List<FolderEntry>> list(String folderId) async {
    final url = Uri.parse(folderId);
    final res = await _send('PROPFIND', url, headers: {'Depth': '1'}, body: _propfindBody);
    final body = utf8.decode(await _readBody(res), allowMalformed: true);
    if (res.statusCode != 207) throw WebDavException('Listing ${_short(url)} failed (HTTP ${res.statusCode})', status: res.statusCode);
    final all = _parse(body, url);
    final self = _normPath(url.path);
    return [for (final e in all) if (_normPath(Uri.parse(e.id).path) != self) e];
  }

  @override
  Future<Uint8List> readRange(String fileId, int start, int count) async {
    if (count <= 0) return Uint8List(0);
    final url = Uri.parse(fileId);
    final res = await _send('GET', url, headers: {'Range': 'bytes=$start-${start + count - 1}'});
    switch (res.statusCode) {
      case 206:
        return _readBody(res);
      case 416: // the range starts at or after the end of the file
        await res.drain<void>();
        return Uint8List(0);
      case 200: // the server ignores ranges: take the part out of the whole file
        if (!_warnedNoRanges) {
          _warnedNoRanges = true;
          onLog?.call('WebDAV: ${root.host} ignores ranged reads, so whole files are downloaded to read parts of them');
        }
        return _slice(res, start, count);
      default:
        await res.drain<void>().catchError((_) {});
        throw WebDavException('Reading ${_short(url)} failed (HTTP ${res.statusCode})', status: res.statusCode);
    }
  }

  @override
  Stream<List<int>> openRead(String fileId) async* {
    final url = Uri.parse(fileId);
    final res = await _send('GET', url);
    if (res.statusCode != 200) {
      await res.drain<void>().catchError((_) {});
      throw WebDavException('Reading ${_short(url)} failed (HTTP ${res.statusCode})', status: res.statusCode);
    }
    yield* res.timeout(responseTimeout, onTimeout: (sink) {
      sink.addError(WebDavException('Reading ${_short(url)} stalled'));
      sink.close();
    }).handleError((Object e) => throw _cutOff(e as IOException), test: (e) => e is IOException);
  }

  /// Closes the connections; the access can't be used afterwards.
  void close() => _client.close(force: true);

  static const _propfindBody = '<?xml version="1.0" encoding="utf-8"?>'
      '<D:propfind xmlns:D="DAV:"><D:prop>'
      '<D:resourcetype/><D:getcontentlength/><D:getlastmodified/><D:displayname/>'
      '</D:prop></D:propfind>';

  Future<HttpClientResponse> _send(String method, Uri url, {Map<String, String> headers = const {}, String? body}) async {
    if (!_sameServer(url)) throw WebDavException('${_short(url)} is not on ${root.host}');
    try {
      final req = await _client.openUrl(method, url).timeout(connectTimeout + responseTimeout);
      req.followRedirects = method == 'GET';
      if (_auth != null) req.headers.set(HttpHeaders.authorizationHeader, _auth);
      headers.forEach(req.headers.set);
      if (body != null) {
        final bytes = utf8.encode(body);
        req.headers.contentType = ContentType('application', 'xml', charset: 'utf-8');
        req.contentLength = bytes.length;
        req.add(bytes);
      }
      return await req.close().timeout(responseTimeout);
    } on TimeoutException {
      throw WebDavException('${root.host} did not answer');
    } on SocketException catch (e) {
      throw WebDavException('${root.host} can\'t be reached (${e.osError?.message ?? e.message})');
    } on HandshakeException catch (e) {
      throw WebDavException('Secure connection to ${root.host} failed (${e.message})');
    } on HttpException catch (e) {
      throw WebDavException('${root.host}: ${e.message}');
    }
  }

  /// Only the book folder's own server gets the login.
  bool _sameServer(Uri u) => u.scheme == root.scheme && u.host == root.host && u.port == root.port;

  /// The connection broke while an answer was arriving: the server can't be
  /// reached, like any other network failure (quiet, not an error).
  WebDavException _cutOff(IOException e) => WebDavException('${root.host} stopped answering ($e)');

  Future<Uint8List> _readBody(HttpClientResponse res) async {
    final b = BytesBuilder(copy: false);
    try {
      await for (final chunk in res.timeout(responseTimeout, onTimeout: (sink) {
        sink.addError(WebDavException('${root.host} stopped answering'));
        sink.close();
      })) {
        b.add(chunk);
      }
    } on IOException catch (e) {
      throw _cutOff(e);
    }
    return b.takeBytes();
  }

  /// [count] bytes from [start] of a whole-file answer, without keeping the
  /// rest; stops reading once it has them.
  Future<Uint8List> _slice(HttpClientResponse res, int start, int count) async {
    final out = BytesBuilder(copy: false);
    var pos = 0;
    final done = Completer<void>();
    late StreamSubscription<List<int>> sub;
    sub = res.timeout(responseTimeout).listen((chunk) {
      final end = pos + chunk.length;
      if (end > start && pos < start + count) {
        final from = start > pos ? start - pos : 0;
        final to = (start + count < end ? start + count : end) - pos;
        out.add(chunk.sublist(from, to));
      }
      pos = end;
      if (pos >= start + count && !done.isCompleted) {
        done.complete();
        unawaited(sub.cancel());
      }
    }, onError: (Object e) {
      if (!done.isCompleted) {
        done.completeError(switch (e) {
          TimeoutException() => WebDavException('${root.host} stopped answering'),
          IOException() => _cutOff(e),
          _ => e,
        });
      }
    }, onDone: () {
      if (!done.isCompleted) done.complete();
    }, cancelOnError: true);
    await done.future;
    return out.takeBytes();
  }

  /// The `<multistatus>` answer as entries, resolved against [base].
  List<FolderEntry> _parse(String body, Uri base) {
    final XmlDocument doc;
    try {
      doc = XmlDocument.parse(body);
    } on XmlException catch (e) {
      throw FormatException('Not a WebDAV listing: ${e.message}');
    }
    const dav = 'DAV:';
    final out = <FolderEntry>[];
    for (final r in doc.findAllElements('response', namespace: dav)) {
      final href = r.getElement('href', namespace: dav)?.innerText.trim();
      if (href == null || href.isEmpty) continue;
      // Only the properties the server could give (status 200).
      XmlElement? prop;
      for (final ps in r.findElements('propstat', namespace: dav)) {
        final st = ps.getElement('status', namespace: dav)?.innerText ?? '';
        if (st.contains(' 200')) prop = ps.getElement('prop', namespace: dav);
      }
      if (prop == null) continue;
      final isDir = prop.getElement('resourcetype', namespace: dav)?.getElement('collection', namespace: dav) != null;
      var url = base.resolve(href);
      if (!_sameServer(url)) continue;
      if (isDir && !url.path.endsWith('/')) url = url.replace(path: '${url.path}/');
      final segments = url.pathSegments.where((s) => s.isNotEmpty).toList();
      final name = segments.isEmpty ? '' : segments.last; // pathSegments are decoded
      final len = int.tryParse(prop.getElement('getcontentlength', namespace: dav)?.innerText.trim() ?? '');
      out.add(FolderEntry(
        id: url.toString(),
        name: name,
        isDir: isDir,
        size: isDir ? -1 : (len ?? -1),
        modified: _date(prop.getElement('getlastmodified', namespace: dav)?.innerText.trim()),
      ));
    }
    return out;
  }

  static DateTime? _date(String? s) {
    if (s == null || s.isEmpty) return null;
    try {
      return HttpDate.parse(s);
    } on Object {
      return DateTime.tryParse(s)?.toUtc();
    }
  }

  /// A path to compare: decoded (servers differ in what they escape), no
  /// trailing slash.
  static String _normPath(String p) {
    var d = Uri.decodeComponent(p);
    while (d.length > 1 && d.endsWith('/')) {
      d = d.substring(0, d.length - 1);
    }
    return d;
  }

  String _short(Uri u) => Uri.decodeComponent(u.path);
}
