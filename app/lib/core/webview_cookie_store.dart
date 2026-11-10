import 'package:plugin_services/plugin_services.dart';
import 'package:webview_all/webview_all.dart';

/// Merges the plugin-response jar with the WebView's cookies. The WebView wins
/// on a name clash: it holds what the user just earned (a solved Cloudflare
/// check, a login), while the jar may hold a stale value from an earlier
/// response that would otherwise keep shadowing it.
List<CookiePair> mergeCookies(List<CookiePair> memory, List<CookiePair> webView) {
  final fresh = {for (final c in webView) c.name};
  return [
    for (final c in memory)
      if (!fresh.contains(c.name)) c,
    ...webView,
  ];
}

/// Cookies shared between plugin HTTP and the in-app WebView. The WebView's
/// store persists across restarts and holds Cloudflare clearance and site
/// logins; cookies set on plugin responses are written back to it. Cookies are
/// handled as raw name/value strings, never validated by `dart:io`'s strict
/// Cookie class, so unusual values can't break requests.
class WebViewCookieStore implements CookieStore {
  WebViewCookieStore({WebViewCookieManager? manager}) : _manager = manager ?? WebViewCookieManager();

  final WebViewCookieManager _manager;
  final _memory = MemoryCookieStore();

  @override
  Future<List<CookiePair>> cookiesFor(Uri url) async {
    final fromMemory = await _memory.cookiesFor(url);
    List<WebViewCookie> fromWebView;
    try {
      fromWebView = await _manager.getCookies(domain: url);
    } catch (_) {
      fromWebView = const [];
    }
    return mergeCookies(fromMemory, [
      for (final c in fromWebView)
        if (c.name.isNotEmpty) (name: c.name, value: c.value),
    ]);
  }

  @override
  Future<void> saveSetCookies(Uri url, List<String> setCookieHeaders) async {
    await _memory.saveSetCookies(url, setCookieHeaders);
    for (final header in setCookieHeaders) {
      final c = SetCookie.parse(header);
      if (c == null) continue;
      try {
        await _manager.setCookie(WebViewCookie(
          name: c.name,
          value: c.value,
          domain: c.domain ?? url.host,
          path: c.path ?? '/',
        ));
      } catch (_) {
        // The memory jar still has it for plugin requests.
      }
    }
  }
}
