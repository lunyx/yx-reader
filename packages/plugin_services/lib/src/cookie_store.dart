import 'dart:io';

/// Cookies shared by plugin requests. The app's implementation also mirrors
/// cookies to and from the in-app WebView, so Cloudflare clearance and logins
/// obtained there are used by plugins (and vice versa).
abstract interface class CookieStore {
  /// Cookies to send to [url].
  Future<List<Cookie>> cookiesFor(Uri url);

  /// Stores cookies from a response to [url].
  Future<void> save(Uri url, List<Cookie> cookies);
}

/// In-memory RFC 6265-style jar: domain, path, secure and expiry matching.
class MemoryCookieStore implements CookieStore {
  MemoryCookieStore({DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  final DateTime Function() _now;
  final _cookies = <String, _Stored>{}; // key: domain|path|name

  @override
  Future<List<Cookie>> cookiesFor(Uri url) async {
    final now = _now();
    _cookies.removeWhere((_, c) => c.expires != null && c.expires!.isBefore(now));
    final host = url.host.toLowerCase();
    final path = url.path.isEmpty ? '/' : url.path;
    final matches = _cookies.values.where((c) =>
        (c.hostOnly ? host == c.domain : (host == c.domain || host.endsWith('.${c.domain}'))) &&
        _pathMatches(path, c.path) &&
        (!c.secure || url.scheme == 'https'));
    // Longer paths first, as browsers send them.
    final sorted = matches.toList()..sort((a, b) => b.path.length.compareTo(a.path.length));
    return [for (final c in sorted) Cookie(c.name, c.value)];
  }

  @override
  Future<void> save(Uri url, List<Cookie> cookies) async {
    final now = _now();
    for (final c in cookies) {
      final hostOnly = c.domain == null || c.domain!.isEmpty;
      final domain = (hostOnly ? url.host : c.domain!).toLowerCase().replaceFirst(RegExp(r'^\.'), '');
      if (!hostOnly && !(url.host.toLowerCase() == domain || url.host.toLowerCase().endsWith('.$domain'))) {
        continue; // a site may not set cookies for another domain
      }
      final path = (c.path == null || c.path!.isEmpty) ? _defaultPath(url) : c.path!;
      final expires = c.maxAge != null ? now.add(Duration(seconds: c.maxAge!)) : c.expires;
      final key = '$domain|$path|${c.name}';
      if (expires != null && !expires.isAfter(now)) {
        _cookies.remove(key);
      } else {
        _cookies[key] = _Stored(c.name, c.value, domain, path, hostOnly, c.secure, expires);
      }
    }
  }

  static bool _pathMatches(String requestPath, String cookiePath) =>
      requestPath == cookiePath ||
      (requestPath.startsWith(cookiePath) &&
          (cookiePath.endsWith('/') || requestPath[cookiePath.length] == '/'));

  static String _defaultPath(Uri url) {
    final p = url.path;
    if (p.isEmpty || !p.startsWith('/') || p.lastIndexOf('/') == 0) return '/';
    return p.substring(0, p.lastIndexOf('/'));
  }
}

class _Stored {
  _Stored(this.name, this.value, this.domain, this.path, this.hostOnly, this.secure, this.expires);
  final String name, value, domain, path;
  final bool hostOnly, secure;
  final DateTime? expires;
}
