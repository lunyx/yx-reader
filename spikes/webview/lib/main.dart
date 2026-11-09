// WebView device test for yx-reader (see docs/evaluations/webview.md).
// Checks what the app needs from webview_all: reading cookies, capturing the
// auth headers a site sends (session mirroring), reading localStorage, reusing
// Cloudflare clearance from Dart's HTTP client, and renewing a login in an
// offscreen session. Secrets are never shown in full.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_all/webview_all.dart';

void main() => runApp(const SpikeApp());

/// Same UA for the WebView and Dart's HTTP client: Cloudflare ties clearance to it.
final String userAgent = Platform.isAndroid
    ? 'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Mobile Safari/537.36'
    : 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36';

const wuxiaOidcKey = 'oidc.user:https://identity.wuxiaworld.com:wuxiaworld_spa';

/// Injected before page scripts: reports auth headers the page's own code sends.
const captureScript = r'''
(function () {
  if (window.__yxCapture) return; window.__yxCapture = true;
  var AUTH = /^(authorization|x-csrf-token|x-xsrf-token|x-auth-token|x-access-token)$/i;
  function send(url, name, value) {
    try { YxCapture.postMessage(JSON.stringify({ url: String(url), name: name, value: String(value) })); } catch (e) {}
  }
  function scan(url, h) {
    if (!h) return;
    if (typeof Headers !== 'undefined' && h instanceof Headers) h.forEach(function (v, k) { if (AUTH.test(k)) send(url, k, v); });
    else if (Array.isArray(h)) h.forEach(function (p) { if (AUTH.test(p[0])) send(url, p[0], p[1]); });
    else Object.keys(h).forEach(function (k) { if (AUTH.test(k)) send(url, k, h[k]); });
  }
  var origFetch = window.fetch;
  if (origFetch) window.fetch = function (input, init) {
    try {
      var url = typeof input === 'string' ? input : (input && input.url) || String(input);
      scan(url, (init && init.headers) || (input && input.headers));
    } catch (e) {}
    return origFetch.apply(this, arguments);
  };
  var open = XMLHttpRequest.prototype.open, setHeader = XMLHttpRequest.prototype.setRequestHeader;
  XMLHttpRequest.prototype.open = function (m, u) { this.__yxUrl = u; return open.apply(this, arguments); };
  XMLHttpRequest.prototype.setRequestHeader = function (k, v) { if (AUTH.test(k)) send(this.__yxUrl, k, v); return setHeader.apply(this, arguments); };
})();
''';

String mask(String s) => s.length <= 10 ? '*' * s.length : '${s.substring(0, 6)}… (${s.length} chars)';

class Captured {
  Captured(this.host, this.name, this.value, this.time);
  final String host;
  final String name;
  final String value;
  final DateTime time;
}

class SpikeApp extends StatelessWidget {
  const SpikeApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'WebView spike',
        theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
        home: const SpikeHome(),
      );
}

class SpikeHome extends StatefulWidget {
  const SpikeHome({super.key});
  @override
  State<SpikeHome> createState() => _SpikeHomeState();
}

class _SpikeHomeState extends State<SpikeHome> {
  final controller = WebViewController();
  final cookies = WebViewCookieManager();
  final urlField = TextEditingController(text: 'https://www.wuxiaworld.com/');
  final log = <String>[];
  final captured = <Captured>[];
  var currentUrl = '';
  var progress = 0;

  @override
  void initState() {
    super.initState();
    _setUp(controller).then((_) => controller.loadRequest(Uri.parse(urlField.text)));
    controller.setNavigationDelegate(NavigationDelegate(
      onProgress: (p) => setState(() => progress = p),
      onPageFinished: (url) => setState(() {
        currentUrl = url;
        urlField.text = url;
      }),
    ));
    _note('Platform: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}');
  }

  Future<void> _setUp(WebViewController c) async {
    await c.setJavaScriptMode(JavaScriptMode.unrestricted);
    await c.setUserAgent(userAgent);
    await c.addJavaScriptChannel('YxCapture', onMessageReceived: _onCapture);
    final supported = await c.isUserScriptInjectionSupported(WebViewUserScriptInjectionTime.documentStart);
    if (supported) {
      await c.addUserScript(const WebViewUserScript(
          source: captureScript, injectionTime: WebViewUserScriptInjectionTime.documentStart, forMainFrameOnly: false));
    } else {
      _note('FAIL user scripts at document start are not supported on this platform');
    }
  }

  void _onCapture(JavaScriptMessage m) {
    final j = jsonDecode(m.message) as Map<String, dynamic>;
    final host = Uri.tryParse(j['url'] as String)?.host ?? '?';
    final name = (j['name'] as String).toLowerCase();
    final value = j['value'] as String;
    final isNew = !captured.any((c) => c.host == host && c.name == name && c.value == value);
    captured.add(Captured(host, name, value, DateTime.now()));
    if (isNew) _note('Captured $name for $host: ${mask(value)}');
  }

  void _note(String s) {
    final line = '${DateTime.now().toIso8601String().substring(11, 19)} $s';
    debugPrint(line);
    if (mounted) {
      setState(() => log.add(line));
    } else {
      log.add(line);
    }
  }

  Future<String?> _js(WebViewController c, String code) async {
    final r = await c.runJavaScriptReturningResult(code);
    if (r is String && r.startsWith('"')) return jsonDecode(r) as String?; // Android quotes strings
    if (r is String && r == 'null') return null;
    return r.toString();
  }

  // --- tests ---

  /// Runs the checks that don't need a restart and prints a ✅/❌ summary.
  Future<void> runAll() async {
    _note('━━ Run all checks ━━');
    final wuxia = Uri.parse('https://www.wuxiaworld.com/');
    final wuxiaCookies = await cookies.getCookies(domain: wuxia).catchError((_) => <WebViewCookie>[]);
    _note('${wuxiaCookies.isNotEmpty ? '✅' : '❌'} Cookies readable for wuxiaworld.com: ${wuxiaCookies.length}');
    final auths = captured.where((c) => c.name == 'authorization' && c.host.endsWith('wuxiaworld.com')).toList();
    _note('${auths.isNotEmpty ? '✅' : '❌'} Captured Wuxia World Authorization headers: ${auths.length}'
        '${auths.isEmpty ? ' (log in with the site\'s own Login button, then open a novel)' : ''}');
    if (currentUrl.contains('wuxiaworld.com')) {
      final oidc = await _js(controller, 'localStorage.getItem(${jsonEncode(wuxiaOidcKey)})').catchError((_) => null);
      _note('${oidc != null ? '✅' : '❌'} Wuxia login token in localStorage${oidc == null ? ' (not logged in, or not on wuxiaworld.com)' : ''}');
    } else {
      _note('ℹ️ Open Wuxia World in the Browser tab to check its localStorage');
    }
    if (auths.isNotEmpty) await testWuxiaToken();
    final cf = Uri.parse('https://nowsecure.nl/');
    final cfCookies = await cookies.getCookies(domain: cf).catchError((_) => <WebViewCookie>[]);
    final hasClearance = cfCookies.any((c) => c.name == 'cf_clearance');
    _note('${hasClearance ? '✅' : 'ℹ️'} cf_clearance for nowsecure.nl ${hasClearance ? 'present' : 'not present yet (open Cloudflare test and wait for it to pass)'}');
    if (hasClearance) {
      final saved = currentUrl;
      currentUrl = 'https://nowsecure.nl/';
      await testDartHttp();
      currentUrl = saved;
    }
    _note('━━ done ━━');
  }

  Future<void> testCookies() async {
    final uri = Uri.parse(currentUrl.isEmpty ? urlField.text : currentUrl);
    try {
      final list = await cookies.getCookies(domain: uri);
      _note('Cookies for ${uri.host}: ${list.length} '
          '[${list.map((c) => c.name).join(', ')}]'
          '${list.any((c) => c.name == 'cf_clearance') ? ' — cf_clearance PRESENT' : ''}');
    } catch (e) {
      _note('FAIL getCookies: $e');
    }
  }

  Future<void> testLocalStorage() async {
    try {
      final keys = await _js(controller, 'JSON.stringify(Object.keys(localStorage))');
      _note('localStorage keys: $keys');
      final oidc = await _js(controller, 'localStorage.getItem(${jsonEncode(wuxiaOidcKey)})');
      if (oidc != null) {
        final u = jsonDecode(oidc) as Map<String, dynamic>;
        final exp = DateTime.fromMillisecondsSinceEpoch(((u['expires_at'] as num?) ?? 0).toInt() * 1000);
        _note('Wuxia OIDC user: access_token ${u['access_token'] == null ? 'missing' : 'present'}, '
            'refresh_token ${u['refresh_token'] == null ? 'missing' : 'present'}, expires $exp');
      }
    } catch (e) {
      _note('FAIL localStorage: $e');
    }
  }

  /// Fetches the current page from Dart with the WebView's cookies and UA.
  Future<void> testDartHttp() async {
    final uri = Uri.parse(currentUrl.isEmpty ? urlField.text : currentUrl);
    final client = HttpClient()..userAgent = userAgent;
    try {
      final list = await cookies.getCookies(domain: uri);
      final req = await client.getUrl(uri);
      if (list.isNotEmpty) req.headers.set('cookie', list.map((c) => '${c.name}=${c.value}').join('; '));
      req.headers.set('accept', 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8');
      req.headers.set('accept-language', 'en-US,en;q=0.9');
      final res = await req.close().timeout(const Duration(seconds: 30));
      final body = await res.transform(utf8.decoder).join();
      final challenged = res.headers.value('cf-mitigated') != null ||
          ((res.statusCode == 403 || res.statusCode == 503) &&
              (body.contains('challenge-platform') || body.contains('Just a moment')));
      _note('Dart HTTP GET ${uri.host}${uri.path} with ${list.length} cookies → ${res.statusCode}'
          '${challenged ? ' — ❌ CLOUDFLARE CHALLENGE (clearance not accepted)' : ' — ✅ page served'}');
    } catch (e) {
      _note('FAIL Dart HTTP: $e');
    } finally {
      client.close();
    }
  }

  /// Session mirroring: use the captured Authorization header from Dart.
  Future<void> testWuxiaToken() async {
    final auth = captured.lastWhere(
        (c) => c.name == 'authorization' && c.host.endsWith('wuxiaworld.com'),
        orElse: () => Captured('', '', '', DateTime(0)));
    if (auth.value.isEmpty) {
      _note('No captured Wuxia World Authorization header yet: log in, then browse a page or two');
      return;
    }
    final client = HttpClient()..userAgent = userAgent;
    try {
      final req = await client.getUrl(Uri.parse('https://identity.wuxiaworld.com/connect/userinfo'));
      req.headers.set('authorization', auth.value);
      final res = await req.close().timeout(const Duration(seconds: 30));
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode == 200) {
        final keys = (jsonDecode(body) as Map<String, dynamic>).keys.join(', ');
        _note('✅ Captured token works from Dart: userinfo 200 (fields: $keys)');
      } else {
        _note('❌ Captured token rejected by userinfo → ${res.statusCode}');
      }
    } catch (e) {
      _note('FAIL userinfo: $e');
    } finally {
      client.close();
    }
  }

  /// Loads Wuxia World in a hidden WebView and waits for a fresh token.
  Future<void> testOffscreenRenew() async {
    if (!await controller.isOffscreenWebViewSupported()) {
      _note('FAIL offscreen WebViews are not supported on this platform');
      return;
    }
    final before = captured.length;
    OffscreenWebViewSession? session;
    try {
      session = await OffscreenWebViewSession.create();
      final c = session.controller;
      await _setUp(c);
      _note('Offscreen: loading wuxiaworld.com…');
      await c.loadRequest(Uri.parse('https://www.wuxiaworld.com/'));
      final deadline = DateTime.now().add(const Duration(seconds: 30));
      while (DateTime.now().isBefore(deadline) &&
          !captured.skip(before).any((x) => x.name == 'authorization')) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      final got = captured.skip(before).where((x) => x.name == 'authorization').toList();
      final oidc = await _js(c, 'localStorage.getItem(${jsonEncode(wuxiaOidcKey)})');
      final exp = oidc == null
          ? 'no OIDC user in offscreen localStorage'
          : 'expires ${DateTime.fromMillisecondsSinceEpoch((((jsonDecode(oidc) as Map)['expires_at'] as num?) ?? 0).toInt() * 1000)}';
      _note(got.isEmpty
          ? '❌ Offscreen session captured no Authorization header in 30 s ($exp)'
          : '✅ Offscreen session captured a token ${mask(got.last.value)} ($exp)');
    } catch (e) {
      _note('FAIL offscreen: $e');
    } finally {
      await session?.close();
    }
  }

  // --- UI ---

  void _go(String url) {
    final u = url.startsWith('http') ? url : 'https://$url';
    urlField.text = u;
    controller.loadRequest(Uri.parse(u));
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('WebView spike'),
          bottom: const TabBar(tabs: [Tab(text: 'Browser'), Tab(text: 'Tests')]),
        ),
        body: TabBarView(
          physics: const NeverScrollableScrollPhysics(),
          children: [
            Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: urlField,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                      onSubmitted: _go,
                    ),
                  ),
                  IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => controller.goBack()),
                  IconButton(icon: const Icon(Icons.refresh), onPressed: () => controller.reload()),
                ]),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(children: [
                  for (final (label, url) in [
                    ('Wuxia World', 'https://www.wuxiaworld.com/'),
                    ('Cloudflare test', 'https://nowsecure.nl/'),
                    ('AllNovelFull', 'https://novgo.net/'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(label: Text(label), onPressed: () => _go(url)),
                    ),
                ]),
              ),
              if (progress < 100) LinearProgressIndicator(value: progress / 100),
              Expanded(child: WebViewWidget(controller: controller)),
            ]),
            ListView(padding: const EdgeInsets.all(12), children: [
              Wrap(spacing: 8, runSpacing: 8, children: [
                FilledButton.tonal(onPressed: runAll, child: const Text('▶ Run all checks')),
                FilledButton(onPressed: testCookies, child: const Text('1. Read cookies')),
                FilledButton(onPressed: testLocalStorage, child: const Text('2. Read localStorage')),
                FilledButton(onPressed: testDartHttp, child: const Text('3. Dart HTTP with cookies')),
                FilledButton(onPressed: testWuxiaToken, child: const Text('4. Use captured Wuxia token')),
                FilledButton(onPressed: testOffscreenRenew, child: const Text('5. Offscreen renew')),
                OutlinedButton.icon(
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy report'),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: log.join('\n')));
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Report copied')));
                  },
                ),
              ]),
              const SizedBox(height: 12),
              Text('Current page: $currentUrl', style: Theme.of(context).textTheme.bodySmall),
              const Divider(),
              for (final line in log.reversed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: SelectableText(line, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                ),
            ]),
          ],
        ),
      ),
    );
  }
}
