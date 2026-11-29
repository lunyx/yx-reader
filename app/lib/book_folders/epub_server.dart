import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'epub.dart';

/// Serves one EPUB's files to the in-app web view over HTTP on this device
/// only (127.0.0.1, a random port, a random first path segment), straight from
/// the zip: a page's own stylesheets, fonts, images and links then work as the
/// publisher made them, with nothing inlined and no size limit. Stop it with [close].
class EpubServer {
  EpubServer._(this._server, this._book, this._token) : _port = _server.port;

  final HttpServer _server;
  final EpubBook _book;
  final String _token;
  final int _port;

  static Future<EpubServer> start(EpubBook book) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final random = Random.secure();
    final token = List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    final s = EpubServer._(server, book, token);
    server.listen(s._handle);
    return s;
  }

  /// Everything the server serves starts with this address.
  String get origin => 'http://127.0.0.1:$_port/$_token/';

  /// The address of a file in the zip.
  Uri urlOf(String zipPath) => Uri(scheme: 'http', host: '127.0.0.1', port: _port, pathSegments: [_token, ...zipPath.split('/')]);

  /// The zip path an address of this server points at, or null.
  String? zipPathOf(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host != '127.0.0.1' || uri.port != _port || uri.pathSegments.isEmpty || uri.pathSegments.first != _token) return null;
    return uri.pathSegments.skip(1).join('/');
  }

  Future<void> close() => _server.close(force: true);

  static const _types = {
    'xhtml': 'text/html; charset=utf-8',
    'html': 'text/html; charset=utf-8',
    'htm': 'text/html; charset=utf-8',
    'css': 'text/css; charset=utf-8',
    'png': 'image/png',
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'gif': 'image/gif',
    'webp': 'image/webp',
    'svg': 'image/svg+xml',
    'woff': 'font/woff',
    'woff2': 'font/woff2',
    'ttf': 'font/ttf',
    'otf': 'font/otf',
  };

  /// Added to every page: fit the phone's width, and keep pictures in proportion
  /// (books made for a fixed page often say `height: 100%`, which stretches them in a scrolling page).
  static const _injected =
      '<meta name="viewport" content="width=device-width, initial-scale=1">'
      '<style>img{max-width:100% !important;height:auto !important}</style>';

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    try {
      final path = request.method == 'GET' ? zipPathOf(request.requestedUri.toString()) : null;
      if (path == null || !_book.hasEntry(path)) {
        response.statusCode = HttpStatus.notFound;
        return;
      }
      final type = _types[path.split('.').last.toLowerCase()] ?? 'application/octet-stream';
      var bytes = await _book.readEntry(path);
      if (type.startsWith('text/html')) bytes = utf8.encode(_inject(utf8.decode(bytes, allowMalformed: true)));
      response
        ..headers.contentType = ContentType.parse(type)
        ..headers.set('Cache-Control', 'no-store')
        ..headers.set('X-Content-Type-Options', 'nosniff')
        ..contentLength = bytes.length
        ..add(bytes);
    } on Object {
      response.statusCode = HttpStatus.internalServerError;
    } finally {
      await response.close();
    }
  }

  static String _inject(String page) {
    final head = RegExp(r'</head\s*>', caseSensitive: false).firstMatch(page);
    if (head != null) return page.replaceRange(head.start, head.start, _injected);
    final body = RegExp(r'<body[^>]*>', caseSensitive: false).firstMatch(page);
    if (body != null) return page.replaceRange(body.start, body.start, _injected);
    return '$_injected$page';
  }
}
