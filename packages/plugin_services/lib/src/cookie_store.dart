import 'dart:io';

/// A cookie as sent in a `Cookie` header. Kept as raw strings: real sites (and
/// WebView cookie stores) contain values that `dart:io`'s strict [Cookie]
/// class rejects (quotes, commas, spaces), which must not break requests.
typedef CookiePair = ({String name, String value});

/// Cookies shared by plugin requests. The app's implementation also mirrors
/// cookies to and from the in-app WebView, so Cloudflare clearance and logins
/// obtained there are used by plugins (and vice versa).
abstract interface class CookieStore {
  /// Cookies to send to [url].
  Future<List<CookiePair>> cookiesFor(Uri url);

  /// Stores cookies from a response to [url], given its raw `Set-Cookie` values.
  Future<void> saveSetCookies(Uri url, List<String> setCookieHeaders);
}

/// One parsed `Set-Cookie` value.
class SetCookie {
  SetCookie(this.name, this.value, {this.domain, this.path, this.expires, this.maxAge, this.secure = false});
  final String name, value;
  final String? domain, path;
  final DateTime? expires;
  final int? maxAge;
  final bool secure;

  /// Lenient parser: accepts any value text; returns null without a name.
  static SetCookie? parse(String header) {
    final parts = header.split(';');
    final eq = parts.first.indexOf('=');
    if (eq <= 0) return null;
    final name = parts.first.substring(0, eq).trim();
    var value = parts.first.substring(eq + 1).trim();
    if (name.isEmpty) return null;
    if (value.length >= 2 && value.startsWith('"') && value.endsWith('"')) value = value.substring(1, value.length - 1);
    String? domain, path;
    DateTime? expires;
    int? maxAge;
    var secure = false;
    for (final attr in parts.skip(1)) {
      final i = attr.indexOf('=');
      final key = (i < 0 ? attr : attr.substring(0, i)).trim().toLowerCase();
      final v = i < 0 ? '' : attr.substring(i + 1).trim();
      switch (key) {
        case 'domain':
          domain = v.isEmpty ? null : v;
        case 'path':
          path = v.isEmpty ? null : v;
        case 'expires':
          try {
            expires = HttpDate.parse(v);
          } catch (_) {}
        case 'max-age':
          maxAge = int.tryParse(v);
        case 'secure':
          secure = true;
      }
    }
    return SetCookie(name, value, domain: domain, path: path, expires: expires, maxAge: maxAge, secure: secure);
  }
}

/// In-memory RFC 6265-style jar: domain, path, secure and expiry matching.
class MemoryCookieStore implements CookieStore {
  MemoryCookieStore({DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  final DateTime Function() _now;
  final _cookies = <String, _Stored>{}; // key: domain|path|name

  @override
  Future<List<CookiePair>> cookiesFor(Uri url) async {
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
    return [for (final c in sorted) (name: c.name, value: c.value)];
  }

  @override
  Future<void> saveSetCookies(Uri url, List<String> setCookieHeaders) async {
    for (final header in setCookieHeaders) {
      final c = SetCookie.parse(header);
      if (c != null) save(url, c);
    }
  }

  /// Stores one parsed cookie set by [url].
  void save(Uri url, SetCookie c) {
    final now = _now();
    final hostOnly = c.domain == null;
    final domain = (hostOnly ? url.host : c.domain!).toLowerCase().replaceFirst(RegExp(r'^\.'), '');
    final host = url.host.toLowerCase();
    if (!hostOnly && !(host == domain || host.endsWith('.$domain'))) return; // not for another domain
    final path = c.path ?? _defaultPath(url);
    final expires = c.maxAge != null ? now.add(Duration(seconds: c.maxAge!)) : c.expires;
    final key = '$domain|$path|${c.name}';
    if (expires != null && !expires.isAfter(now)) {
      _cookies.remove(key);
    } else {
      _cookies[key] = _Stored(c.name, c.value, domain, path, hostOnly, c.secure, expires);
    }
  }

  static bool _pathMatches(String requestPath, String cookiePath) =>
      requestPath == cookiePath ||
      (requestPath.startsWith(cookiePath) && (cookiePath.endsWith('/') || requestPath[cookiePath.length] == '/'));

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
