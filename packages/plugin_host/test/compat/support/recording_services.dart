// HostServices for the compatibility suite: replays committed, redacted
// recordings, or (COMPAT_MODE=record) fetches live and records them.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:plugin_host/plugin_host.dart';

import 'redact.dart';

enum CompatMode { replay, record }

CompatMode get compatMode =>
    Platform.environment['COMPAT_MODE'] == 'record' ? CompatMode.record : CompatMode.replay;

/// Response headers worth keeping; everything else (cookies, tokens, tracking) is dropped.
const _keptResponseHeaders = {'content-type', 'location', 'link'};
const _secretQueryParams = {'token', 'access_token', 'key', 'api_key', 'apikey', 'auth', 'session', 'sid', 'sig', 'signature'};

class RecordingFailure implements Exception {
  RecordingFailure(this.message);
  final String message;
  @override
  String toString() => 'RecordingFailure: $message';
}

class RecordingServices implements HostServices {
  RecordingServices(this.dir, this.mode);

  final Directory dir;
  final CompatMode mode;
  final _pending = <String, Map<String, Object?>>{};
  final _storage = <String, Map<String, String>>{};
  final List<String> missing = [];
  HttpClient? _client;
  DateTime _lastLive = DateTime.fromMillisecondsSinceEpoch(0);
  Future<void> _queue = Future.value();

  static const politeGap = Duration(milliseconds: 1200);

  /// Stable file name for a request: readable slug + hash of method, URL and body.
  static String keyFor(BridgeRequest r) {
    final digest = sha256.convert([...utf8.encode('${r.method} ${r.url}\n'), ...?r.body]).toString();
    final uri = Uri.tryParse(r.url);
    final slug = '${uri?.host ?? ''}${uri?.path ?? ''}'
        .replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_')
        .replaceAll(RegExp(r'_+$'), '');
    final short = slug.length > 60 ? slug.substring(0, 60) : slug;
    return '${r.method}_${short}_${digest.substring(0, 12)}';
  }

  @override
  Future<BridgeResponse> fetch(String pluginId, BridgeRequest request) async {
    final key = keyFor(request);
    if (mode == CompatMode.replay) {
      final file = File('${dir.path}/$key.json');
      if (!file.existsSync()) {
        missing.add('${request.method} ${request.url}');
        throw StateError('No recording for ${request.method} ${request.url} ($key.json). '
            'The plugin now makes different requests; re-record with tool/record_compat.sh.');
      }
      return _responseFrom(jsonDecode(file.readAsStringSync()) as Map<String, Object?>);
    }
    // Record: one live request at a time, spaced out.
    final result = Completer<BridgeResponse>();
    _queue = _queue.then((_) async {
      try {
        result.complete(await _live(key, request));
      } catch (e, s) {
        result.completeError(e, s);
      }
    });
    return result.future;
  }

  Future<BridgeResponse> _live(String key, BridgeRequest request) async {
    final wait = politeGap - DateTime.now().difference(_lastLive);
    if (wait > Duration.zero) await Future<void>.delayed(wait);
    _lastLive = DateTime.now();
    final client = _client ??= HttpClient()
      ..userAgent = 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0 Safari/537.36'
      ..connectionTimeout = const Duration(seconds: 20);

    final req = await client.openUrl(request.method, Uri.parse(request.url)).timeout(const Duration(seconds: 30));
    req.followRedirects = request.followRedirects;
    request.headers.forEach((k, v) {
      if (k != 'accept-encoding' && k != 'connection' && k != 'user-agent') req.headers.set(k, v);
    });
    if (request.body != null) req.add(request.body!);
    final res = await req.close().timeout(const Duration(seconds: 30));
    final body = Uint8List.fromList(await res.fold<List<int>>([], (a, c) => a..addAll(c)).timeout(const Duration(seconds: 60)));
    final headers = <String, String>{};
    res.headers.forEach((k, v) => headers[k.toLowerCase()] = v.join(', '));

    if (res.statusCode >= 500) throw RecordingFailure('${request.url} returned ${res.statusCode}; not recording');
    final text = utf8.decode(body, allowMalformed: true);
    if (headers.containsKey('cf-mitigated') || ((res.statusCode == 403 || res.statusCode == 503) && text.contains('challenge-platform'))) {
      throw RecordingFailure('${request.url} returned a Cloudflare challenge; not recording');
    }

    final finalUrl = res.redirects.isEmpty
        ? request.url
        : Uri.parse(request.url).resolveUri(res.redirects.last.location).toString();
    final response = BridgeResponse(
      status: res.statusCode,
      statusText: res.reasonPhrase,
      url: finalUrl,
      headers: {for (final e in headers.entries) if (_keptResponseHeaders.contains(e.key)) e.key: e.value},
      redirected: res.redirects.isNotEmpty,
      body: _redactBody(body, headers['content-type'] ?? '', request.url),
    );
    _pending[key] = _recordJson(request, response);
    return response;
  }

  Uint8List _redactBody(Uint8List body, String contentType, String url) {
    final type = contentType.toLowerCase();
    if (type.contains('grpc')) return redactGrpcWeb(body);
    final charset = RegExp(r'charset=([^;\s]+)').firstMatch(type)?.group(1)?.replaceAll('"', '');
    if (charset != null && !{'utf-8', 'utf8', 'us-ascii', 'ascii'}.contains(charset)) {
      throw RecordingFailure('$url uses charset $charset; recording needs charset-aware redaction first');
    }
    final String text;
    try {
      text = utf8.decode(body);
    } on FormatException {
      if (body.length > 16 * 1024) throw RecordingFailure('$url returned ${body.length} bytes of binary data');
      return body;
    }
    final trimmed = text.trimLeft();
    final String red;
    if (type.contains('json') || ((trimmed.startsWith('{') || trimmed.startsWith('[')) && !type.contains('html'))) {
      try {
        red = jsonEncode(redactJson(jsonDecode(text)));
      } on FormatException {
        return Uint8List.fromList(utf8.encode(redactPlainText(text)));
      }
    } else if (type.contains('html') || type.contains('xml') || trimmed.startsWith('<')) {
      red = redactHtml(text);
    } else if (type.contains('javascript')) {
      red = redactScript(text);
    } else {
      red = redactPlainText(text);
    }
    return Uint8List.fromList(utf8.encode(red));
  }

  static Map<String, Object?> _recordJson(BridgeRequest request, BridgeResponse response) {
    Object? text;
    try {
      text = utf8.decode(response.body);
    } on FormatException {
      text = null;
    }
    return {
      'request': {
        'method': request.method,
        'url': _scrubUrl(request.url),
        if (request.body != null) 'bodySha256': sha256.convert(request.body!).toString(),
      },
      'response': {
        'status': response.status,
        'statusText': response.statusText,
        'url': _scrubUrl(response.url),
        'redirected': response.redirected,
        'headers': response.headers,
        if (text != null) 'bodyText': text else 'bodyBase64': base64.encode(response.body),
      },
    };
  }

  static BridgeResponse _responseFrom(Map<String, Object?> json) {
    final r = json['response']! as Map<String, Object?>;
    final text = r['bodyText'] as String?;
    return BridgeResponse(
      status: r['status']! as int,
      statusText: r['statusText'] as String? ?? '',
      url: r['url']! as String,
      redirected: r['redirected'] as bool? ?? false,
      headers: (r['headers'] as Map<String, Object?>? ?? {}).cast<String, String>(),
      body: text != null ? Uint8List.fromList(utf8.encode(text)) : base64.decode(r['bodyBase64']! as String),
    );
  }

  static String _scrubUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.queryParameters.isEmpty) return url;
    return uri.replace(queryParameters: {
      for (final e in uri.queryParameters.entries)
        e.key: _secretQueryParams.contains(e.key.toLowerCase()) ? 'REDACTED' : e.value,
    }).toString();
  }

  /// Record mode: replaces the plugin's recordings with this run's. Call only
  /// after the whole scenario succeeded, so failed runs save nothing.
  void commit() {
    if (mode != CompatMode.record) return;
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    const encoder = JsonEncoder.withIndent('  ');
    for (final e in _pending.entries) {
      File('${dir.path}/${e.key}.json').writeAsStringSync('${encoder.convert(e.value)}\n');
    }
  }

  void close() => _client?.close(force: true);

  @override
  Future<String> decodeText(Uint8List bytes, String encoding) async => switch (encoding.toLowerCase()) {
        'latin1' || 'iso-8859-1' => latin1.decode(bytes),
        _ => throw UnsupportedError('encoding $encoding'),
      };

  @override
  Future<Map<String, String>> readStorage(String pluginId) async => Map.of(_storage[pluginId] ?? {});

  @override
  void writeStorage(String pluginId, String key, String? itemJson) {
    final s = _storage.putIfAbsent(pluginId, () => {});
    itemJson == null ? s.remove(key) : s[key] = itemJson;
  }

  @override
  Future<WebStorageSnapshot> readWebStorage(String pluginId) async => const WebStorageSnapshot();
}
