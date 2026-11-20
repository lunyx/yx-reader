import 'dart:async';
import 'dart:convert';

import 'package:storage/storage.dart';

/// Whether a source has a saved login.
enum LoginState {
  /// None saved (never logged in, or the source needs none).
  none,

  /// A saved login that is still good.
  active,

  /// A saved login whose token has run out.
  expired,
}

/// A source's login as far as the app can tell: [until] is the earliest expiry
/// among the saved tokens (null if none has a readable expiry).
class LoginStatus {
  const LoginStatus(this.state, [this.until]);
  final LoginState state;
  final DateTime? until;

  bool get expired => state == LoginState.expired;

  @override
  bool operator ==(Object other) => other is LoginStatus && other.state == state && other.until == until;

  @override
  int get hashCode => Object.hash(state, until);
}

/// Session mirroring: auth headers captured from a site's own requests in the
/// WebView, replayed on that plugin's requests to the same host.
///
/// Safety rules:
/// - a header is only captured for hosts under the plugin's site domain;
/// - it is only replayed to the exact host it was captured for;
/// - it never overrides a header the plugin set itself;
/// - expired tokens (JWT `exp`) are not replayed.
class SessionStore {
  SessionStore(this._dao, {DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  final PluginDataDao _dao;
  final DateTime Function() _now;
  final _cache = <String, List<SiteSessionRow>>{};
  final _changes = StreamController<String>.broadcast();

  /// The plugin id whenever its saved logins change (captured, renewed, cleared).
  Stream<String> get changes => _changes.stream;

  /// Whether [host] is the plugin's site host or a subdomain of it
  /// (`api2.wuxiaworld.com` for `https://www.wuxiaworld.com/`).
  static bool isUnderSite(String host, String siteUrl) {
    final siteHost = Uri.tryParse(siteUrl)?.host.toLowerCase();
    if (siteHost == null || siteHost.isEmpty) return false;
    final base = siteHost.startsWith('www.') ? siteHost.substring(4) : siteHost;
    final h = host.toLowerCase();
    return h == base || h.endsWith('.$base');
  }

  /// Records a header the site's own code sent. Returns false if rejected.
  Future<bool> capture({
    required String pluginId,
    required String siteUrl,
    required Uri requestUrl,
    required String header,
    required String value,
  }) async {
    if (!isUnderSite(requestUrl.host, siteUrl)) return false;
    await _dao.saveSession(
      pluginId: pluginId,
      host: requestUrl.host.toLowerCase(),
      header: header,
      value: value,
      expiresAt: jwtExpiry(value),
    );
    _cache.remove(pluginId);
    _changes.add(pluginId);
    return true;
  }

  /// Headers to add to a plugin request to [url].
  Future<Map<String, String>> headersFor(String pluginId, Uri url) async {
    final rows = _cache[pluginId] ??= await _dao.sessionsOf(pluginId);
    final now = _now();
    final host = url.host.toLowerCase();
    return {
      for (final r in rows)
        if (r.host == host && (r.expiresAt == null || r.expiresAt!.isAfter(now))) r.header: r.value,
    };
  }

  /// The plugin's login: none, good (until when), or run out.
  Future<LoginStatus> statusOf(String pluginId) async {
    final rows = _cache[pluginId] ??= await _dao.sessionsOf(pluginId);
    if (rows.isEmpty) return const LoginStatus(LoginState.none);
    final dates = [for (final r in rows) if (r.expiresAt != null) r.expiresAt!]..sort();
    if (dates.isEmpty) return const LoginStatus(LoginState.active);
    return LoginStatus(dates.first.isBefore(_now()) ? LoginState.expired : LoginState.active, dates.first);
  }

  /// Whether the plugin has a saved login whose token has expired, or will within
  /// [within] (a token with no readable expiry can't be judged, so it never does).
  /// A site renews its own token only when it is about to run out, so a margin
  /// larger than that would only make it load the site for nothing.
  Future<bool> needsRenewal(String pluginId, {Duration within = const Duration(minutes: 10)}) async {
    final rows = _cache[pluginId] ??= await _dao.sessionsOf(pluginId);
    final limit = _now().add(within);
    return rows.any((r) => r.expiresAt != null && r.expiresAt!.isBefore(limit));
  }

  Future<void> clear(String pluginId) async {
    await _dao.clearSessions(pluginId);
    _cache.remove(pluginId);
    _changes.add(pluginId);
  }

  /// Expiry of a `Bearer <JWT>` (or bare JWT) value, or null.
  static DateTime? jwtExpiry(String value) {
    final token = value.replaceFirst(RegExp(r'^Bearer\s+', caseSensitive: false), '');
    final parts = token.split('.');
    if (parts.length != 3) return null;
    try {
      final payload = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
      final exp = payload is Map ? payload['exp'] : null;
      return exp is num ? DateTime.fromMillisecondsSinceEpoch((exp * 1000).toInt(), isUtc: true) : null;
    } catch (_) {
      return null;
    }
  }
}
