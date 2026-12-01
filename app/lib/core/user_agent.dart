import 'dart:io';

import 'app_info.dart';

/// The Chrome version used until the device's own WebView has been asked
/// (Chrome stable on Nov 20 2026).
const fallbackChromeMajor = 159;

var _chromeMajor = fallbackChromeMajor;

/// The Chrome version the user agent claims.
int get chromeMajor => _chromeMajor;

/// Sets it (from what the WebView reports, or a test).
void useChromeMajor(int major) => _chromeMajor = major;

/// Chrome's major version in a user agent string, or null.
int? chromeMajorOf(String userAgent) => int.tryParse(RegExp(r'Chrome/(\d+)').firstMatch(userAgent)?.group(1) ?? '');

/// One user agent for the WebView and plugin HTTP: Cloudflare ties clearance
/// to it. The Chrome version in it is the WebView's own (see `ChromeVersion`):
/// a browser claiming to be a version years older than the one that really runs
/// (and sends client hints for) is a bot signal. (A user-configurable override
/// comes with settings.)
String defaultUserAgent() => Platform.isAndroid || Platform.isIOS
    ? 'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/$_chromeMajor.0.0.0 Mobile Safari/537.36'
    : 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/$_chromeMajor.0.0.0 Safari/537.36';

/// An honest user agent for plugin requests: the app, not a browser. Cloudflare
/// can challenge Dart's client when it claims to be Chrome (its connection
/// doesn't look like Chrome's) yet let it through when it doesn't pretend, so a
/// challenged request is retried with this (see `PluginHttpClient.plainUserAgent`).
String plainUserAgent() => 'YxReader/${appVersion.split('+').first} (${Platform.operatingSystem})';
