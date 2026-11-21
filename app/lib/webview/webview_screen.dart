import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:webview_all/webview_all.dart';

import '../core/app_log.dart';
import '../core/services.dart';
import 'capture_script.dart';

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
    services.log.debug(LogSource.browser, 'In-app browser user agent: ${services.userAgent}');
    await _controller.addJavaScriptChannel('YxCapture', onMessageReceived: _onCapture);
    if (await _controller.isUserScriptInjectionSupported(WebViewUserScriptInjectionTime.documentStart)) {
      await _controller.addUserScript(const WebViewUserScript(
          source: captureScript, injectionTime: WebViewUserScriptInjectionTime.documentStart, forMainFrameOnly: false));
    }
    await _controller.setNavigationDelegate(NavigationDelegate(
      onProgress: (p) => mounted ? setState(() => _progress = p) : null,
      onPageFinished: (url) async {
        final t = await _controller.getTitle();
        if (mounted) setState(() => _title = t ?? '');
        await _logLoaded(url, t);
        await _captureWebStorage();
      },
    ));
    await _controller.loadRequest(Uri.parse(widget.url));
  }

  Future<void> _onCapture(JavaScriptMessage m) async {
    final id = widget.pluginId;
    final site = _meta?.site;
    if (id == null || site == null) return;
    final services = ref.read(servicesProvider);
    final host = await recordCapture(services.sessions, pluginId: id, siteUrl: site, message: m.message);
    services.log.info(LogSource.browser, host == null ? 'Ignored a header from outside the plugin site' : 'Captured a sign-in header for $host');
    if (host != null && mounted) setState(() => _captured++);
  }

  /// What a page load left behind, for the debug log: the title (a challenge says "Just a moment…") and the
  /// names of the cookies held for the site (never values), to see whether a clearance cookie was earned.
  Future<void> _logLoaded(String url, String? title) async {
    final log = ref.read(servicesProvider).log;
    try {
      final cookies = await WebViewCookieManager().getCookies(domain: Uri.parse(url));
      log.debug(LogSource.browser,
          'Loaded $url: title "${title ?? ''}", cookies held: ${cookies.isEmpty ? 'none' : cookies.map((c) => c.name).join(', ')}');
    } on Object catch (e) {
      log.debug(LogSource.browser, 'Loaded $url: title "${title ?? ''}" (cookies not readable)', details: e);
    }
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
