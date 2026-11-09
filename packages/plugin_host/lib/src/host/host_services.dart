import 'dart:typed_data';

import 'package:meta/meta.dart';

import '../runtime/plugin_bridge.dart';

/// Captured `localStorage` / `sessionStorage` for one plugin's site.
@immutable
final class WebStorageSnapshot {
  const WebStorageSnapshot({this.localStorage, this.sessionStorage});
  final Object? localStorage;
  final Object? sessionStorage;
}

/// What the plugin host needs from the rest of the app. Lives on the main
/// isolate, which owns network and storage state (shared with the WebView).
abstract interface class HostServices {
  /// Performs a plugin's HTTP request. The implementation applies the user
  /// agent, cookies, session mirroring and rate limits. Throw for network
  /// failures; HTTP error statuses are normal responses.
  Future<BridgeResponse> fetch(String pluginId, BridgeRequest request);

  /// Decodes non-UTF-8 text (e.g. `gbk`, `shift_jis`).
  Future<String> decodeText(Uint8List bytes, String encoding);

  /// All persisted `@libs/storage` items of a plugin: key -> item JSON.
  Future<Map<String, String>> readStorage(String pluginId);

  /// Persists one item; [itemJson] null deletes it. Calls for one plugin
  /// arrive in order.
  void writeStorage(String pluginId, String key, String? itemJson);

  /// Web storage captured by the WebView for this plugin's site.
  Future<WebStorageSnapshot> readWebStorage(String pluginId);
}
