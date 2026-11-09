import 'dart:io';

/// One user agent for the WebView and plugin HTTP: Cloudflare ties clearance
/// to it. (A user-configurable override comes with settings.)
String defaultUserAgent() => Platform.isAndroid || Platform.isIOS
    ? 'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Mobile Safari/537.36'
    : 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36';
