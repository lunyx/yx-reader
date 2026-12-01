import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// A local HTTP server with scripted routes that records requests.
/// Reachable as both `localhost` and `127.0.0.1`, which count as two hosts.
class TestServer {
  TestServer._(this._server);

  static Future<TestServer> start() async {
    final s = TestServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));
    s._server.listen(s._handle);
    return s;
  }

  final HttpServer _server;
  final routes = <String, Future<void> Function(HttpRequest)>{};
  final requests = <({String host, String method, String path, Map<String, String> headers, String body})>[];
  var _active = 0;
  var maxActive = 0;

  int get port => _server.port;
  String url(String path, {String host = 'localhost'}) => 'http://$host:$port$path';

  Future<void> _handle(HttpRequest req) async {
    _active++;
    if (_active > maxActive) maxActive = _active;
    final headers = <String, String>{};
    req.headers.forEach((k, v) => headers[k] = v.join(', '));
    final body = await utf8.decodeStream(req);
    requests.add((host: req.uri.host.isEmpty ? (req.headers.host ?? '') : req.uri.host, method: req.method, path: req.uri.path, headers: headers, body: body));
    try {
      final route = routes[req.uri.path];
      if (route == null) {
        req.response.statusCode = 404;
      } else {
        await route(req);
      }
    } finally {
      _active--;
      await req.response.close();
    }
  }

  Future<void> close() => _server.close(force: true);
}
