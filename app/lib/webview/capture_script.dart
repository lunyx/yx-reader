import 'dart:convert';

import 'package:plugin_services/plugin_services.dart';

/// Injected before page scripts: reports auth headers the site's own code sends
/// (session mirroring). Validated on device with a test app (see docs/evaluations/webview.md).
const captureScript = r'''
(function () {
  if (window.__yxCapture) return; window.__yxCapture = true;
  var AUTH = /^(authorization|x-csrf-token|x-xsrf-token|x-auth-token|x-access-token)$/i;
  function send(url, name, value) {
    try { YxCapture.postMessage(JSON.stringify({ url: new URL(String(url), location.href).href, name: name, value: String(value) })); } catch (e) {}
  }
  function scan(url, h) {
    if (!h) return;
    if (typeof Headers !== 'undefined' && h instanceof Headers) h.forEach(function (v, k) { if (AUTH.test(k)) send(url, k, v); });
    else if (Array.isArray(h)) h.forEach(function (p) { if (AUTH.test(p[0])) send(url, p[0], p[1]); });
    else Object.keys(h).forEach(function (k) { if (AUTH.test(k)) send(url, k, h[k]); });
  }
  var origFetch = window.fetch;
  if (origFetch) window.fetch = function (input, init) {
    try { scan(typeof input === 'string' ? input : (input && input.url) || String(input), (init && init.headers) || (input && input.headers)); } catch (e) {}
    return origFetch.apply(this, arguments);
  };
  var open = XMLHttpRequest.prototype.open, setHeader = XMLHttpRequest.prototype.setRequestHeader;
  XMLHttpRequest.prototype.open = function (m, u) { this.__yxUrl = u; return open.apply(this, arguments); };
  XMLHttpRequest.prototype.setRequestHeader = function (k, v) { if (AUTH.test(k)) send(this.__yxUrl, k, v); return setHeader.apply(this, arguments); };
})();
''';

/// Saves the header a page reported through [captureScript] (the JSON message it
/// posts). Returns the host it was for if it was kept, or null if it was outside
/// the plugin's own site (or not understood).
Future<String?> recordCapture(SessionStore sessions, {required String pluginId, required String siteUrl, required String message}) async {
  final Map<String, dynamic> j;
  try {
    j = jsonDecode(message) as Map<String, dynamic>;
  } on Object {
    return null;
  }
  final url = Uri.tryParse(j['url'] as String? ?? '');
  final name = j['name'] as String?, value = j['value'] as String?;
  if (url == null || name == null || value == null) return null;
  final kept = await sessions.capture(pluginId: pluginId, siteUrl: siteUrl, requestUrl: url, header: name, value: value);
  return kept ? url.host : null;
}
