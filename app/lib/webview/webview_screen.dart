import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:webview_all/webview_all.dart';

import '../core/app_log.dart';
import '../core/services.dart';

/// Injected before page scripts: reports auth headers the site's own code sends
/// (session mirroring). Validated on device with a test app (see docs/evaluations/webview.md).
const _captureScript = r'''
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

/// In-app browser for a source's site: Cloudflare checks, logins (captured for
/// session mirroring) and web storage (for plugins that use it). Cookies are
/// shared with plugin requests through the WebView's cookie store.
class WebViewScreen extends ConsumerStatefulWidget {
  const WebViewScreen({super.key, required this.url, this.pluginId});
  final String url;
  final String? pluginId;

  @override
  ConsumerState<WebViewScreen> createState() => _WebViewScreenState();
}

class _WebViewScreenState extends ConsumerState<WebViewScreen> {
  final _controller = WebViewController();
  var _title = '';
  var _progress = 0;
  var _captured = 0;
  PluginMetadata? _meta;

  @override
  void initState() {
    super.initState();
    _setUp();
  }

  Future<void> _setUp() async {
    final services = ref.read(servicesProvider);
    if (widget.pluginId != null) _meta = services.host.metadata(widget.pluginId!);
    await _controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    await _controller.setUserAgent(services.userAgent);
    await _controller.addJavaScriptChannel('YxCapture', onMessageReceived: _onCapture);
    if (await _controller.isUserScriptInjectionSupported(WebViewUserScriptInjectionTime.documentStart)) {
      await _controller.addUserScript(const WebViewUserScript(
          source: _captureScript, injectionTime: WebViewUserScriptInjectionTime.documentStart, forMainFrameOnly: false));
    }
    await _controller.setNavigationDelegate(NavigationDelegate(
      onProgress: (p) => mounted ? setState(() => _progress = p) : null,
      onPageFinished: (url) async {
        ref.read(servicesProvider).log.debug(LogSource.browser, 'Loaded $url');
        final t = await _controller.getTitle();
        if (mounted) setState(() => _title = t ?? '');
        await _captureWebStorage();
      },
    ));
    await _controller.loadRequest(Uri.parse(widget.url));
  }

  Future<void> _onCapture(JavaScriptMessage m) async {
    final id = widget.pluginId;
    final site = _meta?.site;
    if (id == null || site == null) return;
    final j = jsonDecode(m.message) as Map<String, dynamic>;
    final ok = await ref.read(servicesProvider).sessions.capture(
          pluginId: id,
          siteUrl: site,
          requestUrl: Uri.parse(j['url'] as String),
          header: j['name'] as String,
          value: j['value'] as String,
        );
    ref.read(servicesProvider).log.info(LogSource.browser,
        '${ok ? 'Captured' : 'Ignored (outside the plugin site)'} ${j['name']} for ${Uri.tryParse(j['url'] as String)?.host}: ${j['value']}');
    if (ok && mounted) setState(() => _captured++);
  }

  /// For plugins with webStorageUtilized: keep the site's local/session storage.
  Future<void> _captureWebStorage() async {
    final id = widget.pluginId;
    if (id == null || !(_meta?.webStorageUtilized ?? false)) return;
    Object? read(Object? r) => r is String && r.startsWith('"') ? jsonDecode(jsonDecode(r) as String) : (r is String ? jsonDecode(r) : null);
    try {
      final local = read(await _controller.runJavaScriptReturningResult('JSON.stringify(Object.assign({}, localStorage))'));
      final session = read(await _controller.runJavaScriptReturningResult('JSON.stringify(Object.assign({}, sessionStorage))'));
      final services = ref.read(servicesProvider);
      await services.db.pluginDataDao.saveWebStorage(id, local: local, session: session);
      services.host.setWebStorage(id, WebStorageSnapshot(localStorage: local, sessionStorage: session));
      services.log.debug(LogSource.browser, 'Captured web storage for $id: ${local is Map ? local.length : 0} local, ${session is Map ? session.length : 0} session keys');
    } catch (e) {
      ref.read(servicesProvider).log.warn(LogSource.browser, 'Web storage capture failed', details: e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_title.isEmpty ? widget.url : _title, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16)),
            if (_captured > 0) Text('Signed-in session saved for ${_meta?.name ?? 'this source'}', style: const TextStyle(fontSize: 12)),
          ]),
          actions: [
            IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => _controller.goBack()),
            IconButton(icon: const Icon(Icons.refresh), onPressed: () => _controller.reload()),
          ],
          bottom: _progress < 100
              ? PreferredSize(preferredSize: const Size.fromHeight(2), child: LinearProgressIndicator(value: _progress / 100))
              : null,
        ),
        body: WebViewWidget(controller: _controller),
      );
}
