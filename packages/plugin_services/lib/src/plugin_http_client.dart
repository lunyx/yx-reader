import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:meta/meta.dart';
import 'package:plugin_host/plugin_host.dart';

import 'cookie_store.dart';
import 'host_memory.dart';

/// A request failed at the network level (DNS, connection, TLS, timeout).
class NetworkFailure implements Exception {
  NetworkFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// What requests fail with while the device has no network (e.g. airplane mode),
/// at once, instead of after DNS lookups and retries.
const offlineMessage = "You're offline";

/// One HTTP exchange, for debug logging. Header values are not included.
class HttpLogEntry {
  const HttpLogEntry({
    required this.pluginId,
    required this.method,
    required this.url,
    required this.duration,
    this.status,
    this.bytes,
    this.error,
    this.cookieNames = const [],
    this.note,
    this.details,
  });
  final String? pluginId;
  final String method;
  final Uri url;
  final Duration duration;
  final int? status;
  final int? bytes;
  final String? error;

  /// Names (never values) of the cookies sent, to see whether a clearance cookie went along.
  final List<String> cookieNames;

  /// Extra context: a Cloudflare challenge with its headers, or that a solver answered.
  final String? note;

  /// For an error response (status 400 and up): what was sent (header names, never
  /// values) and what came back (some headers, the start of the page), for the
  /// debug log.
  final String? details;
}

/// The connection died before a response arrived (retryable for safe requests).
/// The request never left this device (host lookup failed, connection
/// refused or timed out while connecting), so it's safe to retry any method.
class _NotSent implements Exception {
  _NotSent(this.message);
  final String message;
}

class _ConnectionLost implements Exception {
  _ConnectionLost(this.message);
  final String message;
  @override
  String toString() => message;
}

/// One request as sent and answered: the response, whether it is a Cloudflare challenge, and the names of the cookies sent.
typedef _Attempt = ({BridgeResponse response, bool challenged, List<String> sent});

/// A response that looks like a Cloudflare challenge page.
class CloudflareChallenge {
  const CloudflareChallenge(this.pluginId, this.url);
  final String? pluginId;
  final Uri url;
}

/// Answers a request that Cloudflare blocked (e.g. through a Byparr/FlareSolverr
/// server), or returns null when it can't. Only GET requests are offered.
typedef ChallengeSolver = Future<BridgeResponse?> Function(Uri url);

/// HTTP for plugin requests: shared cookies, the app's user agent, session
/// headers, per-host limits, manual redirects (so cookies and session headers
/// are re-evaluated per host), timeouts and Cloudflare detection.
class PluginHttpClient {
  PluginHttpClient({
    required this.cookies,
    required this.userAgent,
    HttpClient? client,
    this.connectTimeout = const Duration(seconds: 20),
    this.firstByteTimeout = const Duration(seconds: 10),
    this.responseTimeout = const Duration(seconds: 60),
    this.notSentRetryDelays = const [Duration(seconds: 1), Duration(seconds: 3)],
    this.maxRedirects = 8,
    this.onChallenge,
    this.onLog,
    this.solver,
    this.suppressPrompt,
    this.isOnline,
    this.solverMemory = const Duration(minutes: 15),
    this.plainUserAgent,
    this.plainAgentMemory = const Duration(hours: 24),
    this.plainRefusedMemory = const Duration(minutes: 15),
    DateTime Function()? now,
  })  : _now = now ?? DateTime.now,
        _client = _configure(client ?? HttpClient(), connectTimeout);

  // Mobile networks silently drop idle connections, and a dropped one can't be
  // detected before use (it just never answers). Reuse only within a burst of
  // requests; after a pause, connect fresh.
  static HttpClient _configure(HttpClient c, Duration connectTimeout) => c
    ..autoUncompress = true
    ..connectionTimeout = connectTimeout
    ..idleTimeout = const Duration(seconds: 2);

  /// Drops all pooled connections (in-flight requests finish on the old
  /// client). Call when the app returns to the foreground: while suspended,
  /// idle connections may have died without their idle timers running.
  void resetConnections() {
    final old = _client;
    _client = _configure(HttpClient(), connectTimeout);
    old.close();
  }

  final CookieStore cookies;

  /// The app-wide user agent (also used by the WebView, which Cloudflare requires).
  final String Function() userAgent;

  /// An honest user agent naming the app, not a browser. Cloudflare can challenge a client that
  /// claims to be Chrome but doesn't connect like Chrome (Dart's own TLS and headers), while letting
  /// the same client through when it doesn't pretend: AllNovelFull from a home address, Nov 20 2026.
  /// A challenged request is retried once with this, unless the plugin set its own user agent or a
  /// clearance cookie was sent (that needs the browser's user agent). Null turns the retry off.
  final String Function()? plainUserAgent;

  /// How long a host that let [plainUserAgent] through gets it first.
  final Duration plainAgentMemory;

  /// How long a host that challenged [plainUserAgent] too is not tried with it again (so a host that is
  /// challenged either way costs one request, not two).
  final Duration plainRefusedMemory;
  late final _plainAccepted = HostMemory(plainAgentMemory, _now);
  late final _plainRefused = HostMemory(plainRefusedMemory, _now);
  final Duration connectTimeout;

  /// How long to wait for the response to start. A request sent on a
  /// silently dropped connection hangs; past this it's treated as a lost
  /// connection (retried once on a fresh one for safe requests).
  final Duration firstByteTimeout;

  /// Waits before retrying a request that never left the device (e.g. a
  /// failed DNS lookup while the phone's network settles). Any method is
  /// retried, since nothing was sent.
  final List<Duration> notSentRetryDelays;

  /// Total time allowed for the response body.
  final Duration responseTimeout;
  final int maxRedirects;
  final void Function(CloudflareChallenge)? onChallenge;

  /// Tried when a GET is blocked by a Cloudflare check; if it answers, that
  /// answer is the response and no challenge is reported.
  final ChallengeSolver? solver;

  /// Asked when a challenge went unanswered by the solver: true means don't
  /// report it (a solver is set but unreachable, and the user chose not to be
  /// prompted meanwhile).
  final Future<bool> Function()? suppressPrompt;

  /// How long a host that needed the solver goes straight to it (GET only),
  /// skipping the direct request that would just be blocked again.
  final Duration solverMemory;
  /// False while the device has no network: requests fail at once with [offlineMessage].
  final bool Function()? isOnline;

  final DateTime Function() _now;
  late final _solverHosts = HostMemory(solverMemory, _now);

  /// Called for every request hop (including redirects and failures).
  final void Function(HttpLogEntry)? onLog;
  HttpClient _client;

  /// [value] with every character `dart:io` refuses in a header (anything
  /// outside printable ASCII and tab) percent-encoded as UTF-8. Real cookies
  /// can hold such text: novgo.net's script stores novel titles with curly
  /// quotes in a cookie, which made every request to the site fail. Browsers
  /// send those bytes raw, which `dart:io` can't; servers that read cookies
  /// through URL decoding (PHP does) get the original text back.
  @visibleForTesting
  static String headerSafe(String value) {
    var safe = true;
    for (final c in value.codeUnits) {
      if ((c < 0x20 && c != 0x09) || c > 0x7e) {
        safe = false;
        break;
      }
    }
    if (safe) return value;
    final out = StringBuffer();
    for (final rune in value.runes) {
      if ((rune < 0x20 && rune != 0x09) || rune > 0x7e) {
        for (final b in utf8.encode(String.fromCharCode(rune))) {
          out.write('%${b.toRadixString(16).toUpperCase().padLeft(2, '0')}');
        }
      } else {
        out.writeCharCode(rune);
      }
    }
    return out.toString();
  }

  /// Headers the client owns; plugin values are ignored.
  static const _ownedHeaders = {'host', 'connection', 'content-length', 'accept-encoding', 'transfer-encoding', 'keep-alive', 'te', 'upgrade'};

  /// Sends [request]. [extraHeadersFor] supplies headers per hop (session
  /// mirroring) and never overrides headers the plugin set.
  Future<BridgeResponse> send(
    BridgeRequest request, {
    String? pluginId,
    Future<Map<String, String>> Function(Uri url)? extraHeadersFor,
  }) async {
    if (isOnline != null && !isOnline!()) {
      onLog?.call(HttpLogEntry(
          pluginId: pluginId, method: request.method.toUpperCase(), url: Uri.parse(request.url), duration: Duration.zero, error: offlineMessage));
      throw NetworkFailure(offlineMessage);
    }
    var url = Uri.parse(request.url);
    var method = request.method.toUpperCase();
    var body = request.body;
    var redirected = false;
    var headers = request.headers;
    if (solver != null && method == 'GET' && (body == null || body.isEmpty) && _solverHosts.has(url.host) && !_looksBinary(url) && !_plainAccepted.has(url.host)) {
      final solved = await _solve(pluginId, url, remembered: true);
      if (solved != null) return solved;
      _solverHosts.remove(url.host); // not answering now: ask the site directly again
    }
    for (var hop = 0;; hop++) {
      final hopUrl = url, hopMethod = method;
      final attempt = await _attemptWithAgents(pluginId, hopUrl, hopMethod, headers, body, extraHeadersFor, request.followRedirects);
      final response = attempt.response;
      final location = response.headers['location'];
      final isRedirect = const {301, 302, 303, 307, 308}.contains(response.status) && location != null;
      final challenged = attempt.challenged;
      if (!isRedirect || !request.followRedirects) {
        if (challenged) {
          final solved = hopMethod == 'GET' && solver != null ? await _solve(pluginId, hopUrl) : null;
          if (solved != null) return solved;
          if (suppressPrompt != null && await suppressPrompt!()) {
            onLog?.call(HttpLogEntry(
                pluginId: pluginId, method: hopMethod, url: hopUrl, duration: Duration.zero, note: 'Cloudflare challenge: solver unreachable, web view prompt skipped'));
          } else {
            onChallenge?.call(CloudflareChallenge(pluginId, url));
          }
        }
        return BridgeResponse(
          status: response.status,
          statusText: response.statusText,
          url: url.toString(),
          headers: response.headers,
          redirected: redirected,
          body: response.body,
        );
      }
      if (hop >= maxRedirects) throw NetworkFailure('Too many redirects for ${request.url}');
      final next = url.resolve(location);
      if (next.host != url.host) {
        // Like browsers: credentials the plugin set don't follow a cross-host redirect.
        headers = {
          for (final e in headers.entries)
            if (e.key.toLowerCase() != 'authorization' && e.key.toLowerCase() != 'cookie') e.key: e.value,
        };
      }
      url = next;
      redirected = true;
      if (response.status == 303 || ((response.status == 301 || response.status == 302) && method == 'POST')) {
        method = 'GET';
        body = null;
      }
    }
  }

  /// One hop, going out with the user agent most likely to be let through.
  ///
  /// Cloudflare can challenge a client that claims to be Chrome without connecting like it, yet let it
  /// through when it doesn't pretend ([plainUserAgent]). So, unless the plugin chose its own user agent:
  /// a host that accepted the app's own agent gets it first, any other the browser's. A challenge is tried
  /// once more with the other agent, except when a clearance cookie went along (it belongs to the
  /// browser's agent) or the app's own agent was refused here a little while ago. What worked, and what
  /// didn't, is remembered per host for a while.
  Future<_Attempt> _attemptWithAgents(
    String? pluginId,
    Uri url,
    String method,
    Map<String, String> headers,
    Uint8List? body,
    Future<Map<String, String>> Function(Uri url)? extraHeadersFor,
    bool followRedirects,
  ) async {
    Future<_Attempt> go({String? agent, String? note}) =>
        _attempt(pluginId, url, method, headers, body, extraHeadersFor, followRedirects, userAgent: agent, note: note);

    final plain = plainUserAgent;
    final pluginChoseAgent = headers.keys.any((k) => k.toLowerCase() == 'user-agent');
    if (plain == null || pluginChoseAgent) return go();

    final host = url.host;
    if (_plainAccepted.has(host)) {
      final first = await go(agent: plain(), note: 'sent with the app\'s own user agent (host remembered)');
      if (!first.challenged) return first;
      // It no longer works here (the site changed, or a clearance was earned for the browser's agent): back to that, once.
      _plainAccepted.remove(host);
      final retry = await go(note: 'retried with the browser\'s user agent after the app\'s own was challenged');
      if (retry.challenged) _plainRefused.add(host);
      return retry;
    }

    final first = await go();
    if (!first.challenged || first.sent.contains('cf_clearance') || _plainRefused.has(host)) return first;
    final retry = await go(agent: plain(), note: 'retried with the app\'s own user agent after a Cloudflare challenge');
    if (retry.challenged) {
      _plainRefused.add(host);
      return first;
    }
    _plainRefused.remove(host);
    _plainAccepted.add(host);
    return retry;
  }

  /// One hop: the request (retried once on a fresh connection if a reused one had died), logged,
  /// and whether it is a Cloudflare challenge. [userAgent] replaces the app's for this request.
  Future<_Attempt> _attempt(
    String? pluginId,
    Uri url,
    String method,
    Map<String, String> headers,
    Uint8List? body,
    Future<Map<String, String>> Function(Uri url)? extraHeadersFor,
    bool followRedirects, {
    String? userAgent,
    String? note,
  }) async {
    final sw = Stopwatch()..start();
    final sent = <String>[];
    final sentHeaders = <String>[];
    BridgeResponse response;
    try {
      response = await _hop(pluginId, url, method, headers, body, extraHeadersFor, sent: sent, sentHeaders: sentHeaders, userAgent: userAgent);
    } on _ConnectionLost catch (e) {
      // A reused connection had died (common on mobile networks). Safe
      // requests are retried once on a fresh connection, as browsers do.
      if (!_idempotent.contains(method)) {
        onLog?.call(HttpLogEntry(pluginId: pluginId, method: method, url: url, duration: sw.elapsed, error: e.message));
        throw NetworkFailure(e.message);
      }
      onLog?.call(HttpLogEntry(pluginId: pluginId, method: method, url: url, duration: sw.elapsed, error: '${e.message} (retrying)'));
      sw
        ..reset()
        ..start();
      sent.clear();
      sentHeaders.clear();
      try {
        response = await _hop(pluginId, url, method, headers, body, extraHeadersFor, fresh: true, sent: sent, sentHeaders: sentHeaders, userAgent: userAgent);
      } catch (e) {
        onLog?.call(HttpLogEntry(pluginId: pluginId, method: method, url: url, duration: sw.elapsed, error: '$e'));
        throw e is _ConnectionLost ? NetworkFailure(e.message) : e;
      }
    } catch (e) {
      onLog?.call(HttpLogEntry(pluginId: pluginId, method: method, url: url, duration: sw.elapsed, error: '$e'));
      rethrow;
    }
    final isRedirect = const {301, 302, 303, 307, 308}.contains(response.status) && response.headers['location'] != null;
    final challenged = (!isRedirect || !followRedirects) && _isChallenge(response);
    final notes = [
      ?note,
      if (challenged) 'Cloudflare challenge (cf-mitigated: ${response.headers['cf-mitigated'] ?? '-'}, server: ${response.headers['server'] ?? '-'})',
    ];
    onLog?.call(HttpLogEntry(
      pluginId: pluginId,
      method: method,
      url: url,
      duration: sw.elapsed,
      status: response.status,
      bytes: response.body.length,
      cookieNames: sent,
      note: notes.isEmpty ? null : notes.join('; '),
      details: response.status >= 400 ? _errorDetails(response, sentHeaders, challenged) : null,
    ));
    return (response: response, challenged: challenged, sent: sent);
  }

  static const _idempotent = {'GET', 'HEAD', 'OPTIONS'};

  /// One request, retried after [notSentRetryDelays] while it fails before
  /// anything was sent.
  Future<BridgeResponse> _hop(String? pluginId, Uri url, String method, Map<String, String> headers, Uint8List? body,
      Future<Map<String, String>> Function(Uri url)? extraHeadersFor, {bool fresh = false, List<String>? sent, List<String>? sentHeaders, String? userAgent}) async {
    for (var attempt = 0;; attempt++) {
      final sw = Stopwatch()..start();
      try {
        return await _once(url, method, headers, body, extraHeadersFor, fresh: fresh, sent: sent, sentHeaders: sentHeaders, userAgent: userAgent);
      } on _NotSent catch (e) {
        if (attempt >= notSentRetryDelays.length) throw NetworkFailure(e.message);
        final wait = notSentRetryDelays[attempt];
        onLog?.call(HttpLogEntry(
            pluginId: pluginId, method: method, url: url, duration: sw.elapsed, error: '${e.message} (retrying in ${wait.inMilliseconds} ms)'));
        await Future<void>.delayed(wait);
      }
    }
  }

  Future<BridgeResponse> _once(Uri url, String method, Map<String, String> pluginHeaders, Uint8List? body,
      Future<Map<String, String>> Function(Uri url)? extraHeadersFor, {bool fresh = false, List<String>? sent, List<String>? sentHeaders, String? userAgent}) async {
    try {
      final HttpClientRequest req;
      try {
        req = await _client.openUrl(method, url).timeout(connectTimeout);
      } on SocketException catch (e) {
        throw _NotSent('Network error for ${url.host}: ${e.message}${e.osError == null ? '' : ' (${e.osError!.message})'}');
      } on TimeoutException {
        throw _NotSent('Could not connect to ${url.host} within ${connectTimeout.inSeconds} s');
      }
      req.followRedirects = false;
      // A retry must not land on another pooled connection.
      if (fresh) req.persistentConnection = false;
      req.headers.removeAll(HttpHeaders.userAgentHeader);
      final headers = <String, String>{};
      pluginHeaders.forEach((k, v) {
        final key = k.toLowerCase();
        if (!_ownedHeaders.contains(key)) headers[key] = v;
      });
      headers.putIfAbsent('user-agent', () => userAgent ?? this.userAgent());
      for (final e in (await extraHeadersFor?.call(url) ?? const <String, String>{}).entries) {
        headers.putIfAbsent(e.key.toLowerCase(), () => e.value);
      }
      final jar = await cookies.cookiesFor(url);
      if (jar.isNotEmpty) {
        final fromJar = jar.map((c) => '${c.name}=${c.value}').join('; ');
        headers['cookie'] = headers.containsKey('cookie') ? '${headers['cookie']}; $fromJar' : fromJar;
      }
      sent?.addAll([
        for (final part in (headers['cookie'] ?? '').split(';'))
          if (part.contains('=')) part.substring(0, part.indexOf('=')).trim(),
      ]);
      headers.forEach((k, v) => req.headers.set(k, headerSafe(v)));
      req.headers.set(HttpHeaders.acceptEncodingHeader, 'gzip, deflate');
      sentHeaders
        ?..addAll(headers.keys)
        ..add(HttpHeaders.acceptEncodingHeader);
      if (body != null && body.isNotEmpty) {
        req.contentLength = body.length;
        req.add(body);
      }
      final HttpClientResponse res;
      try {
        res = await req.close().timeout(firstByteTimeout);
      } on TimeoutException {
        throw _ConnectionLost('No response from ${url.host} within ${firstByteTimeout.inSeconds} s');
      }
      final bytes = await res
          .fold<BytesBuilder>(BytesBuilder(copy: false), (b, chunk) => b..add(chunk))
          .timeout(responseTimeout);
      final setCookies = res.headers[HttpHeaders.setCookieHeader];
      if (setCookies != null && setCookies.isNotEmpty) await cookies.saveSetCookies(url, setCookies);
      final responseHeaders = <String, String>{};
      res.headers.forEach((k, v) => responseHeaders[k.toLowerCase()] = v.join(', '));
      return BridgeResponse(
        status: res.statusCode,
        statusText: res.reasonPhrase,
        url: url.toString(),
        headers: responseHeaders,
        body: bytes.takeBytes(),
      );
    } on SocketException catch (e) {
      final m = '${e.message} ${e.osError?.message ?? ''}'.toLowerCase();
      if (m.contains('reset') || m.contains('broken pipe') || m.contains('connection closed')) {
        throw _ConnectionLost('Connection to ${url.host} was dropped (${e.osError?.message ?? e.message})');
      }
      throw NetworkFailure('Network error for ${url.host}: ${e.message}${e.osError == null ? '' : ' (${e.osError!.message})'}');
    } on HandshakeException catch (e) {
      throw NetworkFailure('TLS error for ${url.host}: ${e.message}');
    } on TimeoutException {
      throw NetworkFailure('Timed out talking to ${url.host}');
    } on HttpException catch (e) {
      final m = e.message.toLowerCase();
      if (m.contains('connection closed') || m.contains('connection reset') || m.contains('broken pipe')) {
        throw _ConnectionLost('Connection to ${url.host} was closed before a response (${e.message})');
      }
      throw NetworkFailure('HTTP error for ${url.host}: ${e.message}');
    } on NetworkFailure {
      rethrow;
    } on _ConnectionLost {
      rethrow;
    } on _NotSent {
      rethrow;
    } catch (e) {
      // Anything else (e.g. a malformed header) is reported with its real cause
      // rather than surfacing as an anonymous failure.
      throw NetworkFailure('Request to ${url.host} failed: $e');
    }
  }

  /// The response looks like a Cloudflare challenge.
  bool _isChallenge(BridgeResponse r) {
    if (onChallenge == null && solver == null) return false;
    if (r.status != 403 && r.status != 503) return false;
    final mitigated = r.headers['cf-mitigated']?.contains('challenge') ?? false;
    final server = r.headers['server']?.toLowerCase().contains('cloudflare') ?? false;
    return mitigated || (server && _looksLikeChallenge(r.body));
  }

  /// Images, fonts and other files the solver (which returns text) can't carry.
  static bool _looksBinary(Uri url) => RegExp(r'\.(jpe?g|png|gif|webp|avif|bmp|ico|svg|woff2?|ttf|otf|mp3|mp4|webm|pdf|zip)$', caseSensitive: false)
      .hasMatch(url.path);

  final _solving = <String, Future<BridgeResponse?>>{};

  /// One solve per page at a time: a retry while the first is still under way (the plugin call timed out,
  /// the screen was opened again) shares it, instead of putting a second browser tab on the solver.
  Future<BridgeResponse?> _solve(String? pluginId, Uri url, {bool remembered = false}) {
    return _solving[url.toString()] ??= _solveOnce(pluginId, url, remembered: remembered).whenComplete(() {
      _solving.remove(url.toString()); // block body: returning the removed future would make it await itself
    });
  }

  /// Asks the solver; any failure just means "not solved".
  Future<BridgeResponse?> _solveOnce(String? pluginId, Uri url, {bool remembered = false}) async {
    final sw = Stopwatch()..start();
    try {
      final r = await solver!(url);
      onLog?.call(HttpLogEntry(
        pluginId: pluginId,
        method: 'GET',
        url: url,
        duration: sw.elapsed,
        status: r?.status,
        bytes: r?.body.length,
        note: r == null
            ? 'solver did not answer'
            : remembered
                ? 'answered by the Cloudflare solver (host remembered, direct request skipped)'
                : 'answered by the Cloudflare solver',
      ));
      // Remember only a real answer: a solver that returned an error page is no reason to skip the direct request.
      if (r != null && r.status < 400) _solverHosts.add(url.host);
      return r;
    } catch (e) {
      onLog?.call(HttpLogEntry(pluginId: pluginId, method: 'GET', url: url, duration: sw.elapsed, error: 'solver failed: $e'));
      return null;
    }
  }

  static const _interestingHeaders = [
    'server',
    'cf-ray',
    'cf-mitigated',
    'cf-cache-status',
    'content-type',
    'content-length',
    'location',
    'retry-after',
    'www-authenticate',
  ];

  /// For the debug log of an error response: what was sent and what came back,
  /// enough to tell a Cloudflare challenge from a block, a rate limit or a plain
  /// refusal. Header names only for the request; never values.
  static String _errorDetails(BridgeResponse r, List<String> sentHeaders, bool challenged) {
    final server = r.headers['server']?.toLowerCase() ?? '';
    final lines = <String>[
      'request headers sent: ${sentHeaders.isEmpty ? '-' : sentHeaders.join(', ')}',
      'response headers: ${[for (final k in _interestingHeaders) if (r.headers[k] != null) '$k: ${r.headers[k]}'].join('; ')}',
      if (challenged)
        'treated as a Cloudflare challenge'
      else if ((r.status == 403 || r.status == 503) && server.contains('cloudflare'))
        'behind Cloudflare but not treated as a challenge: no cf-mitigated header and no challenge text (it may be a block by address or by the app\'s connection)',
      'page starts: ${_excerpt(r)}',
    ];
    return lines.join('\n');
  }

  /// The title and the first words of the text of the response (tags dropped), or its size if it isn't text.
  static String _excerpt(BridgeResponse r) {
    final type = (r.headers['content-type'] ?? '').toLowerCase();
    if (r.body.isEmpty) return '(empty)';
    if (type.isNotEmpty && !RegExp(r'text|json|xml|html|javascript').hasMatch(type)) return '(${r.body.length} bytes of $type)';
    final raw = utf8.decode(r.body.take(16384).toList(), allowMalformed: true);
    final title = RegExp(r'<title[^>]*>([\s\S]*?)</title>', caseSensitive: false).firstMatch(raw)?.group(1)?.trim();
    final text = raw
        .replaceAll(RegExp(r'<(script|style)[^>]*>[\s\S]*?</\1>', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final head = text.length > 300 ? '${text.substring(0, 300)}…' : text;
    return '${title == null || title.isEmpty ? '' : 'title "$title"; '}"$head"';
  }

  /// The text of a real challenge page ("Just a moment…", or the settings its
  /// script reads). The `challenge-platform` script alone is not one: Cloudflare
  /// puts it on ordinary pages of the sites it serves (bot detection), so a plain
  /// 403 or 503 from the site itself carries it too. Pages that are challenges
  /// without either text still have the `cf-mitigated` header.
  static bool _looksLikeChallenge(Uint8List body) {
    final head = String.fromCharCodes(body.take(16384));
    return head.contains('Just a moment') || head.contains('_cf_chl_opt');
  }

  void close() => _client.close(force: true);
}
