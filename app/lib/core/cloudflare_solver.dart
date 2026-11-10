import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:plugin_host/plugin_host.dart';

/// Where the solver's settings are stored.
const solverSettingKey = 'cloudflareSolver';

/// The Cloudflare solver's settings.
class SolverSettings {
  const SolverSettings({this.url, this.quietWhenUnreachable = true});

  /// The Byparr server's address; null when off.
  final String? url;

  /// While the solver is set but can't be reached (away from home, VPN off),
  /// don't prompt for the web view on every blocked request: it works again
  /// when it can be reached.
  final bool quietWhenUnreachable;

  Map<String, Object?> toJson() => {'url': url ?? '', 'quietWhenUnreachable': quietWhenUnreachable};

  static SolverSettings fromJson(Object? json) {
    if (json is! Map) return const SolverSettings();
    final url = (json['url'] as String?)?.trim();
    return SolverSettings(
      url: url == null || url.isEmpty ? null : url,
      quietWhenUnreachable: json['quietWhenUnreachable'] is bool ? json['quietWhenUnreachable'] as bool : true,
    );
  }
}

/// What a browser makes of a non-HTML reply (JSON, plain text): it shows the
/// text inside a viewer page, with `<`, `>`, `&` and quotes escaped. Returns
/// the original text, or [page] unchanged when it isn't such a page or the
/// reply really was HTML.
String unwrapBrowserText(String page, {String? contentType}) {
  final type = (contentType ?? '').toLowerCase();
  if (type.contains('html') || type.isEmpty) return page;
  final m = RegExp(r'<pre[^>]*>([\s\S]*)</pre>', caseSensitive: false).firstMatch(page);
  if (m == null) return page;
  return m
      .group(1)!
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&amp;', '&');
}

/// Fetches pages that Cloudflare blocks through a Byparr (FlareSolverr-style)
/// server, which runs a real browser. Its clearance is tied to the server's IP
/// and browser, so the page it returns is used, not its cookies. GET only:
/// POST and custom headers aren't passed on by Byparr.
class CloudflareSolver {
  CloudflareSolver({
    required Future<String?> Function() baseUrl,
    this.maxConcurrent = 3,
    this.connectTimeout = const Duration(milliseconds: 1500),
    this.requestTimeout = const Duration(seconds: 80),
    this.unreachableBackoff = const Duration(seconds: 60),
    DateTime Function()? now,
  })  : _baseUrl = baseUrl,
        _now = now ?? DateTime.now;

  final Future<String?> Function() _baseUrl;

  /// A solve runs a browser on the server: a few at a time, not dozens.
  final int maxConcurrent;
  final Duration connectTimeout, requestTimeout, unreachableBackoff;
  final DateTime Function() _now;

  var _running = 0;
  final _waiting = <Completer<void>>[];
  DateTime? _unreachableUntil;

  static String? normalize(String? url) {
    var u = url?.trim() ?? '';
    if (u.isEmpty) return null;
    if (!u.contains('://')) u = 'http://$u';
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    return u;
  }

  /// A solver is set but couldn't be reached a moment ago (so it isn't being asked).
  Future<bool> get setButUnreachable async {
    if (normalize(await _baseUrl()) == null) return false;
    final until = _unreachableUntil;
    return until != null && _now().isBefore(until);
  }

  /// The page at [url] as the solver's browser saw it, or null when no solver
  /// is set or it was unreachable a moment ago. Throws when it was asked and failed.
  Future<BridgeResponse?> solve(Uri url) async {
    final base = normalize(await _baseUrl());
    if (base == null) return null;
    final until = _unreachableUntil;
    if (until != null && _now().isBefore(until)) return null;
    await _acquire();
    try {
      final reply = await _post(base, {'cmd': 'request.get', 'url': url.toString(), 'maxTimeout': 60000});
      if (reply['status'] != 'ok') throw StateError('Solver: ${reply['message'] ?? 'no answer'}');
      final solution = reply['solution'];
      if (solution is! Map) throw StateError('Solver: no solution in the answer');
      final headers = <String, String>{
        for (final e in (solution['headers'] as Map? ?? const {}).entries) '${e.key}'.toLowerCase(): '${e.value}',
      }..removeWhere((k, _) => const {'content-length', 'content-encoding', 'transfer-encoding'}.contains(k));
      // The solver returns text; it can't carry an image or other file.
      final type = (headers['content-type'] ?? '').toLowerCase();
      if (RegExp(r'^(image|audio|video|font)/|application/(octet-stream|pdf|zip)').hasMatch(type)) return null;
      final text = unwrapBrowserText('${solution['response'] ?? ''}', contentType: headers['content-type']);
      return BridgeResponse(
        status: (solution['status'] as num?)?.toInt() ?? 200,
        url: '${solution['url'] ?? url}',
        headers: headers,
        body: Uint8List.fromList(utf8.encode(text)),
      );
    } finally {
      _release();
    }
  }

  /// "Byparr 3.0.4" when the server at [baseUrl] answers its health check.
  static Future<String> check(String baseUrl, {Duration timeout = const Duration(seconds: 6)}) async {
    final base = normalize(baseUrl);
    if (base == null) throw StateError('Enter the address first');
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final req = await client.getUrl(Uri.parse('$base/health')).timeout(timeout);
      final res = await req.close().timeout(timeout);
      final body = await res.transform(utf8.decoder).join().timeout(timeout);
      if (res.statusCode != 200) throw StateError('The server answered ${res.statusCode}');
      final json = jsonDecode(body);
      final version = json is Map ? json['version'] : null;
      return version == null ? 'Solver reachable' : 'Byparr $version';
    } on FormatException {
      throw StateError('That address is not a Byparr server');
    } on SocketException catch (e) {
      throw StateError('Could not connect: ${e.message}');
    } on TimeoutException {
      throw StateError('No answer within ${timeout.inSeconds} s');
    } finally {
      client.close(force: true);
    }
  }

  Future<Map<String, dynamic>> _post(String base, Map<String, Object?> payload) async {
    final client = HttpClient()..connectionTimeout = connectTimeout;
    try {
      final req = await client.postUrl(Uri.parse('$base/v1')).timeout(connectTimeout);
      req.headers.contentType = ContentType.json;
      req.add(utf8.encode(jsonEncode(payload)));
      final res = await req.close().timeout(requestTimeout);
      final body = await res.transform(utf8.decoder).join().timeout(requestTimeout);
      final json = jsonDecode(body);
      if (json is! Map<String, dynamic>) throw StateError('Solver: unexpected answer');
      return json;
    } on SocketException catch (e) {
      // Not on the VPN, server off: don't make every blocked request wait for this.
      _unreachableUntil = _now().add(unreachableBackoff);
      throw StateError('Solver unreachable: ${e.message}');
    } on TimeoutException {
      _unreachableUntil = _now().add(unreachableBackoff);
      throw StateError('Solver did not answer in time');
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _acquire() async {
    if (_running < maxConcurrent) {
      _running++;
      return;
    }
    final c = Completer<void>();
    _waiting.add(c);
    await c.future; // the slot is handed over by _release
  }

  void _release() {
    if (_waiting.isNotEmpty) {
      _waiting.removeAt(0).complete();
    } else {
      _running--;
    }
  }
}
