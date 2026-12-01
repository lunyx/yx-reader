import 'package:storage/storage.dart';
import 'package:webview_all/webview_all.dart';

import 'app_log.dart';
import 'user_agent.dart';

/// Keeps the Chrome version in the app's user agent equal to the WebView's.
///
/// The WebView updates itself, so a version written into the app goes stale; a
/// user agent years behind the browser that sends the request is something
/// Cloudflare holds against it. The version is read from the WebView's own
/// user agent at most once a week, and the last one is kept for the next start.
class ChromeVersion {
  static const settingKey = 'chromeVersion';
  static const every = Duration(days: 7);

  /// Uses the version found last time, before anything is requested.
  static Future<void> load(AppDatabase db) async {
    final saved = await db.settingsDao.getSetting(settingKey);
    final major = saved is Map ? saved['major'] : null;
    if (major is int && major > 0) useChromeMajor(major);
  }

  /// Asks the WebView for its version if that hasn't been done this week. Never throws.
  static Future<void> refresh(
    AppDatabase db, {
    Future<String?> Function()? readUserAgent,
    DateTime Function()? now,
    AppLog? log,
  }) async {
    final clock = now ?? DateTime.now;
    try {
      final saved = await db.settingsDao.getSetting(settingKey);
      final checked = saved is Map && saved['checkedAt'] is int ? DateTime.fromMillisecondsSinceEpoch(saved['checkedAt'] as int) : null;
      if (checked != null && clock().difference(checked) < every) return;
      final ua = await (readUserAgent ?? _fromWebView)();
      final major = ua == null ? null : chromeMajorOf(ua);
      if (major == null) {
        log?.debug(LogSource.browser, 'The WebView gave no Chrome version (user agent: ${ua ?? 'none'}); keeping $chromeMajor');
        return;
      }
      if (major != chromeMajor) log?.info(LogSource.browser, 'The WebView is Chrome $major: the user agent follows it (was $chromeMajor)');
      useChromeMajor(major);
      await db.settingsDao.setSetting(settingKey, {'major': major, 'checkedAt': clock().millisecondsSinceEpoch});
    } on Object catch (e) {
      log?.debug(LogSource.browser, 'Could not read the WebView version', details: e);
    }
  }

  static Future<String?> _fromWebView() => WebViewController().getUserAgent();
}
