import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:plugin_host/plugin_host.dart';

import 'cookie_store.dart';
import 'host_limiter.dart';

/// A request failed at the network level (DNS, connection, TLS, timeout).
class NetworkFailure implements Exception {
  NetworkFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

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
  });
  final String? pluginId;
  final String method;
  final Uri url;
  final Duration duration;
  final int? status;
  final int? bytes;
  final String? error;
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

/// A response that looks like a Cloudflare challenge page.
class CloudflareChallenge {
  const CloudflareChallenge(this.pluginId, this.url);
  final String? pluginId;
  final Uri url;
}

/// HTTP for plugin requests: shared cookies, the app's user agent, session
/// headers, per-host limits, manual redirects (so cookies and session headers
/// are re-evaluated per host), timeouts and Cloudflare detection.
class PluginHttpClient {
  PluginHttpClient({
    required this.cookies,
    required this.userAgent,
    HostLimiter? limiter,
    HttpClient? client,
    this.connectTimeout = const Duration(seconds: 20),
    this.firstByteTimeout = const Duration(seconds: 10),
    this.responseTimeout = const Duration(seconds: 60),
    this.notSentRetryDelays = const [Duration(seconds: 1), Duration(seconds: 3)],
    this.maxRedirects = 8,
    this.onChallenge,
    this.onLog,
  })  : limiter = limiter ?? HostLimiter(),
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
  final HostLimiter limiter;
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

  /// Called for every request hop (including redirects and failures).
  final void Function(HttpLogEntry)? onLog;
  HttpClient _client;

  /// Headers the client owns; plugin values are ignored.
  static const _ownedHeaders = {'host', 'connection', 'content-length', 'accept-encoding', 'transfer-encoding', 'keep-alive', 'te', 'upgrade'};

  /// Sends [request]. [extraHeadersFor] supplies headers per hop (session
  /// mirroring) and never overrides headers the plugin set.
  Future<BridgeResponse> send(
    BridgeRequest request, {
    String? pluginId,
    Future<Map<String, String>> Function(Uri url)? extraHeadersFor,
  }) async {
    var url = Uri.parse(request.url);
    var method = request.method.toUpperCase();
    var body = request.body;
    var redirected = false;
    var headers = request.headers;
    for (var hop = 0;; hop++) {
      final hopHeaders = headers;
      final hopUrl = url, hopMethod = method;
      final sw = Stopwatch()..start();
      BridgeResponse response;
      try {
        response = await _hop(pluginId, url, method, hopHeaders, body, extraHeadersFor);
      } on _ConnectionLost catch (e) {
        // A reused connection had died (common on mobile networks). Safe
        // requests are retried once on a fresh connection, as browsers do.
        onLog?.call(HttpLogEntry(pluginId: pluginId, method: hopMethod, url: hopUrl, duration: sw.elapsed, error: '${e.message} (retrying)'));
        if (!_idempotent.contains(hopMethod)) {
          throw NetworkFailure(e.message);
        }
        sw
          ..reset()
          ..start();
        try {
          response = await _hop(pluginId, url, method, hopHeaders, body, extraHeadersFor, fresh: true);
        } catch (e) {
          onLog?.call(HttpLogEntry(pluginId: pluginId, method: hopMethod, url: hopUrl, duration: sw.elapsed, error: '$e'));
          throw e is _ConnectionLost ? NetworkFailure(e.message) : e;
        }
      } catch (e) {
        onLog?.call(HttpLogEntry(pluginId: pluginId, method: hopMethod, url: hopUrl, duration: sw.elapsed, error: '$e'));
        rethrow;
      }
      onLog?.call(HttpLogEntry(
          pluginId: pluginId, method: hopMethod, url: hopUrl, duration: sw.elapsed, status: response.status, bytes: response.body.length));
      final location = response.headers['location'];
      final isRedirect = const {301, 302, 303, 307, 308}.contains(response.status) && location != null;
      if (!isRedirect || !request.followRedirects) {
        _detectChallenge(pluginId, url, response);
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

  static const _idempotent = {'GET', 'HEAD', 'OPTIONS'};

  /// One request, retried after [notSentRetryDelays] while it fails before
  /// anything was sent.
  Future<BridgeResponse> _hop(String? pluginId, Uri url, String method, Map<String, String> headers, Uint8List? body,
      Future<Map<String, String>> Function(Uri url)? extraHeadersFor, {bool fresh = false}) async {
    for (var attempt = 0;; attempt++) {
      final sw = Stopwatch()..start();
      try {
        return await limiter.run(url.host, () => _once(url, method, headers, body, extraHeadersFor, fresh: fresh));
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
      Future<Map<String, String>> Function(Uri url)? extraHeadersFor, {bool fresh = false}) async {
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
      headers.putIfAbsent('user-agent', userAgent);
      for (final e in (await extraHeadersFor?.call(url) ?? const <String, String>{}).entries) {
        headers.putIfAbsent(e.key.toLowerCase(), () => e.value);
      }
      final jar = await cookies.cookiesFor(url);
      if (jar.isNotEmpty) {
        final fromJar = jar.map((c) => '${c.name}=${c.value}').join('; ');
        headers['cookie'] = headers.containsKey('cookie') ? '${headers['cookie']}; $fromJar' : fromJar;
      }
      headers.forEach(req.headers.set);
      req.headers.set(HttpHeaders.acceptEncodingHeader, 'gzip, deflate');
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

  void _detectChallenge(String? pluginId, Uri url, BridgeResponse r) {
    if (onChallenge == null || (r.status != 403 && r.status != 503)) return;
    final mitigated = r.headers['cf-mitigated']?.contains('challenge') ?? false;
    final server = r.headers['server']?.toLowerCase().contains('cloudflare') ?? false;
    if (mitigated || (server && _looksLikeChallenge(r.body))) onChallenge!(CloudflareChallenge(pluginId, url));
  }

  static bool _looksLikeChallenge(Uint8List body) {
    final head = String.fromCharCodes(body.take(4096));
    return head.contains('Just a moment') || head.contains('challenge-platform');
  }

  void close() => _client.close(force: true);
}
