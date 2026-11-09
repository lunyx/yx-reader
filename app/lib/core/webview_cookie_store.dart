import 'dart:io';

import 'package:plugin_services/plugin_services.dart';
import 'package:webview_all/webview_all.dart';

/// Cookies shared between plugin HTTP and the in-app WebView. The WebView's
/// store persists across restarts and holds Cloudflare clearance and site
/// logins; cookies set on plugin responses are written back to it.
class WebViewCookieStore implements CookieStore {
  WebViewCookieStore({WebViewCookieManager? manager}) : _manager = manager ?? WebViewCookieManager();

  final WebViewCookieManager _manager;
  final _memory = MemoryCookieStore();

  @override
  Future<List<Cookie>> cookiesFor(Uri url) async {
    final fromMemory = await _memory.cookiesFor(url);
    List<WebViewCookie> fromWebView;
    try {
      fromWebView = await _manager.getCookies(domain: url);
    } catch (_) {
      fromWebView = const [];
    }
    final names = {for (final c in fromMemory) c.name};
    return [
      ...fromMemory,
      for (final c in fromWebView)
        if (!names.contains(c.name)) Cookie(c.name, c.value),
    ];
  }

  @override
  Future<void> save(Uri url, List<Cookie> cookies) async {
    await _memory.save(url, cookies);
    for (final c in cookies) {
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
