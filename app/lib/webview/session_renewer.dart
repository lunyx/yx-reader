import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:plugin_services/plugin_services.dart';
import 'package:webview_all/webview_all.dart';

import '../core/app_log.dart';
import 'capture_script.dart';

/// A browser that loads a page without showing it.
abstract class HiddenBrowser {
  /// Loads [url] with [script] injected before the page's own scripts, handing
  /// every message the script posts to [onMessage], until [isDone] says so or
  /// [timeout] passes.
  Future<void> load(
    Uri url, {
    required String userAgent,
    required String script,
    required void Function(String message) onMessage,
    required bool Function() isDone,
    required Duration timeout,
  });
}

/// The real one: an offscreen WebView sharing the in-app browser's storage, so
/// the site finds the login you made there.
class WebViewHiddenBrowser implements HiddenBrowser {
  @override
  Future<void> load(
    Uri url, {
    required String userAgent,
    required String script,
    required void Function(String message) onMessage,
    required bool Function() isDone,
    required Duration timeout,
  }) async {
    final session = await OffscreenWebViewSession.create();
    try {
      final c = session.controller;
      await c.setJavaScriptMode(JavaScriptMode.unrestricted);
      await c.setUserAgent(userAgent);
      await c.addJavaScriptChannel('YxCapture', onMessageReceived: (m) => onMessage(m.message));
      if (await c.isUserScriptInjectionSupported(WebViewUserScriptInjectionTime.documentStart)) {
        await c.addUserScript(WebViewUserScript(source: script, injectionTime: WebViewUserScriptInjectionTime.documentStart, forMainFrameOnly: false));
      }
      await c.loadRequest(url);
      final end = DateTime.now().add(timeout);
      while (!isDone() && DateTime.now().isBefore(end)) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    } finally {
      await session.close();
    }
  }
}

/// How a try at renewing a login went.
enum Renewal {
  /// The login was fine (or there is none): nothing was done.
  notNeeded,

  /// It had run out and the site renewed it.
  renewed,

  /// It had run out and could not be renewed (or a try failed a little while ago).
  failed,
}

/// Renews a source's saved login when it has run out, by letting the site's own
/// page do it in a hidden browser: its code uses the refresh token it keeps
/// (Wuxia World's does this silently), then makes an authenticated request, which
/// the capture script reports and the [SessionStore] saves.
///
/// After a failed try it doesn't try again for [retryAfter], so opening chapter
/// after chapter doesn't make each one wait. It is a [ChangeNotifier] so a screen
/// can say "Renewing your login…" while one is under way.
class SessionRenewer extends ChangeNotifier {
  SessionRenewer({
    required this.sessions,
    required this.siteOf,
    required this.userAgent,
    required this.log,
    HiddenBrowser? browser,
    this.timeout = const Duration(seconds: 30),
    this.retryAfter = const Duration(minutes: 10),
    DateTime Function()? now,
  })  : browser = browser ?? WebViewHiddenBrowser(),
        _now = now ?? DateTime.now;

  final SessionStore sessions;

  /// The plugin's site address (null if it isn't installed).
  final Future<String?> Function(String pluginId) siteOf;
  final String Function() userAgent;
  final AppLog log;
  final HiddenBrowser browser;

  /// How long one try may take, unless a caller asks for less.
  final Duration timeout;
  final Duration retryAfter;
  final DateTime Function() _now;

  final _running = <String, Future<Renewal>>{};
  final _failedAt = <String, DateTime>{};

  /// Whether a renewal for [pluginId] is under way right now.
  bool isRenewing(String pluginId) => _running.containsKey(pluginId);

  /// Renews the plugin's login if it has expired (or is about to). Never throws.
  /// Asking twice at once shares one load.
  Future<Renewal> renewIfNeeded(String pluginId, {Duration? timeout}) async {
    if (!await sessions.needsRenewal(pluginId)) return Renewal.notNeeded;
    final failed = _failedAt[pluginId];
    if (failed != null && _now().difference(failed) < retryAfter) return Renewal.failed;
    final running = _running[pluginId] ??= _renew(pluginId, timeout ?? this.timeout).whenComplete(() {
      _running.remove(pluginId); // block body: returning the removed future would make it await itself
      notifyListeners();
    });
    notifyListeners();
    return running;
  }

  Future<Renewal> _renew(String pluginId, Duration timeout) async {
    try {
      final site = await siteOf(pluginId);
      if (site == null) return Renewal.failed;
      log.info(LogSource.browser, 'The login for $pluginId has expired: renewing it in a hidden browser');
      var renewed = false;
      final pending = <Future<void>>[];
      await browser.load(
        Uri.parse(site),
        userAgent: userAgent(),
        script: captureScript,
        timeout: timeout,
        isDone: () => renewed,
        onMessage: (m) => pending.add(() async {
          final host = await recordCapture(sessions, pluginId: pluginId, siteUrl: site, message: m);
          if (host != null && !await sessions.needsRenewal(pluginId)) renewed = true;
        }()),
      );
      await Future.wait(pending);
      if (renewed) {
        _failedAt.remove(pluginId);
        log.info(LogSource.browser, 'The login for $pluginId was renewed');
        return Renewal.renewed;
      }
      _failedAt[pluginId] = _now();
      log.warn(LogSource.browser, 'The login for $pluginId could not be renewed (its refresh token may have run out): log in again from its page in the in-app browser');
      return Renewal.failed;
    } on Object catch (e) {
      _failedAt[pluginId] = _now();
      log.warn(LogSource.browser, 'Renewing the login for $pluginId failed', details: e);
      return Renewal.failed;
    }
  }
}
