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

/// What Byparr said when it did not solve: its status, and its message or the
/// detail of its error (a server error has no `message`), cut short.
String describeReply(Map<String, dynamic> reply) {
  final parts = [
    if (reply['status'] != null) 'status "${reply['status']}"',
    for (final k in const ['message', 'detail', 'error']) if (reply[k] != null) '$k: ${reply[k]}',
  ];
  final text = parts.isEmpty ? jsonEncode(reply) : parts.join(', ');
  return text.length > 300 ? '${text.substring(0, 300)}…' : text;
}

/// What to say when the server at [base] answered with something that isn't
/// Byparr's JSON: which address, the status, and the title or first words of the
/// page, so a wrong address or port, a proxy error or a login page is obvious.
String describeNotByparr(Uri base, int status, String? contentType, String body) {
  final title = RegExp(r'<title[^>]*>([\s\S]*?)</title>', caseSensitive: false).firstMatch(body)?.group(1)?.trim();
  final text = body.replaceAll(RegExp(r'<(script|style)[^>]*>[\s\S]*?</\1>', caseSensitive: false), ' ').replaceAll(RegExp(r'<[^>]*>'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  final what = title != null && title.isNotEmpty ? 'titled "$title"' : (text.isEmpty ? 'empty' : 'starting "${text.length > 120 ? '${text.substring(0, 120)}…' : text}"');
  return 'Solver: ${base.host}${base.hasPort ? ':${base.port}' : ''} answered HTTP $status (${contentType ?? 'no content type'}) with a page $what, not Byparr\'s JSON. '
      'Is the address and port right, and is Byparr behind a proxy that is returning an error or a login page?';
}

/// Fetches pages that Cloudflare blocks through a Byparr (FlareSolverr-style)
/// server, which runs a real browser. Its clearance is tied to the server's IP
/// and browser, so the page it returns is used, not its cookies. GET only:
/// POST and custom headers aren't passed on by Byparr.
class CloudflareSolver {
  CloudflareSolver({
    required Future<String?> Function() baseUrl,
    this.connectTimeout = const Duration(milliseconds: 1500),
    this.requestTimeout = const Duration(seconds: 55),
    this.solveTimeout = const Duration(seconds: 45),
    this.longWait = const Duration(seconds: 15),
    this.unreachableBackoff = const Duration(seconds: 60),
    DateTime Function()? now,
  })  : _baseUrl = baseUrl,
        _now = now ?? DateTime.now;

  final Future<String?> Function() _baseUrl;

  final Duration connectTimeout, requestTimeout, unreachableBackoff;

  /// How long the solver's browser may spend on a page. Under the plugin call limit (60 s), so a
  /// failed solve is reported by the solver instead of the call timing out first with nothing said.
  final Duration solveTimeout;

  /// A failure after waiting this long (a proxy cutting a long solve, the server giving up) is the
  /// solver failing, not the solver being out of reach: it must not hide the web view prompt.
  final Duration longWait;
  final DateTime Function() _now;

  DateTime? _unreachableUntil;

  /// Addresses that redirected (a proxy sending http to https): the address to use instead, so each solve doesn't start with the redirect.
  final _redirected = <String, String>{};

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
    final typed = normalize(await _baseUrl());
    if (typed == null) return null;
    final base = _redirected[typed] ?? typed;
    final until = _unreachableUntil;
    if (until != null && _now().isBefore(until)) return null;
    final reply = await _post(base, {'cmd': 'request.get', 'url': url.toString(), 'maxTimeout': solveTimeout.inMilliseconds});
    if (reply['status'] != 'ok') throw StateError('Solver: ${describeReply(reply)}');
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
      Object? json;
      try {
        json = jsonDecode(body);
      } on FormatException {
        throw StateError(describeNotByparr(Uri.parse(base), res.statusCode, res.headers.contentType?.mimeType, body));
      }
      if (res.statusCode != 200) throw StateError('The server answered ${res.statusCode}');
      final version = json is Map ? json['version'] : null;
      final answered = version == null ? 'Solver reachable' : 'Byparr $version';
      // Solving is a POST to /v1, a different request from this GET: a redirect or a proxy rule can let one
      // through and not the other. Any JSON answer to a harmless command shows the POST gets through.
      final probe = CloudflareSolver(baseUrl: () async => base, connectTimeout: timeout, requestTimeout: timeout);
      await probe._post(base, {'cmd': 'sessions.list'});
      final moved = probe._redirected[base] ?? (res.redirects.isEmpty ? null : res.redirects.last.location.toString());
      return moved == null ? answered : '$answered. The address redirects to ${Uri.parse(moved).scheme}://${Uri.parse(moved).authority}: use that address to save a round trip.';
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
    final waited = Stopwatch()..start();
    var connected = false;
    try {
      // The API is POST only, so a redirect (a proxy sending http to https, 301 to 308) is followed with the
      // same POST, which Dart's client doesn't do by itself. Only to the same host: this is your own server.
      var url = Uri.parse('$base/v1');
      late HttpClientResponse res;
      for (var hops = 0;; hops++) {
        final req = await client.postUrl(url).timeout(connectTimeout);
        connected = true;
        req.followRedirects = false;
        req.headers.contentType = ContentType.json;
        req.add(utf8.encode(jsonEncode(payload)));
        res = await req.close().timeout(requestTimeout);
        final location = res.headers.value('location');
        if (!const {301, 302, 303, 307, 308}.contains(res.statusCode) || location == null) break;
        await res.drain<void>();
        final next = url.resolve(location);
        if (next.host != url.host) throw StateError('Solver: ${url.host} redirects to ${next.host}. Use that address in the settings.');
        if (hops >= 4) throw StateError('Solver: ${url.host} redirects too many times');
        url = next;
      }
      final moved = url.toString();
      if (moved != '$base/v1' && moved.endsWith('/v1')) _redirected[base] = moved.substring(0, moved.length - 3);
      final body = await res.transform(utf8.decoder).join().timeout(requestTimeout);
      Object? json;
      try {
        json = jsonDecode(body);
      } on FormatException {
        // Not Byparr: a web page from whatever answers at this address (a reverse proxy's error page, a login page, another service).
        throw StateError(describeNotByparr(Uri.parse(base), res.statusCode, res.headers.contentType?.mimeType, body));
      }
      if (json is! Map<String, dynamic>) throw StateError('Solver: unexpected answer');
      return json;
    } on IOException catch (e) {
      final why = e is SocketException ? e.message : '$e';
      // After a long wait it is the solve that failed (a proxy cut it, the server gave up), not the way to the server.
      if (waited.elapsed >= longWait) throw StateError('Solver gave up after ${waited.elapsed.inSeconds} s: $why. A proxy in front of it may be cutting long solves; the solver\'s own log says what it was doing.');
      // Quickly: no route (VPN off), server off, a connection dropped (the network changed).
      // Don't make every blocked request wait for this.
      _unreachableUntil = _now().add(unreachableBackoff);
      throw StateError('Solver unreachable: $why');
    } on TimeoutException {
      // No connection at all is the server being out of reach. On Windows a closed port isn't refused at
      // once (it retries for about 2 s), so a server that is off shows up here rather than as an IOException.
      if (!connected) {
        _unreachableUntil = _now().add(unreachableBackoff);
        throw StateError('Solver unreachable: no connection within ${connectTimeout.inMilliseconds} ms');
      }
      if (waited.elapsed >= longWait) throw StateError('Solver did not answer within ${waited.elapsed.inSeconds} s');
      _unreachableUntil = _now().add(unreachableBackoff);
      throw StateError('Solver did not answer in time');
    } finally {
      client.close(force: true);
    }
  }
}
