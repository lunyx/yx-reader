import 'dart:async';
import 'dart:typed_data';

import 'package:plugin_host/plugin_host.dart';
import 'package:storage/storage.dart';

import 'plugin_http_client.dart';
import 'session_store.dart';
import 'text_decoding.dart' as text;

/// Production [HostServices]: plugin HTTP through [PluginHttpClient] with
/// session mirroring, charset decoding, and plugin storage in the app database
/// (write-behind, batched).
class AppHostServices implements HostServices {
  AppHostServices({
    required this.db,
    required this.http,
    required this.sessions,
    required this.siteOf,
    this.storageFlushDelay = const Duration(milliseconds: 250),
  });

  final AppDatabase db;
  final PluginHttpClient http;
  final SessionStore sessions;

  /// The plugin's site URL (from its metadata), used to scope session headers.
  final String? Function(String pluginId) siteOf;
  final Duration storageFlushDelay;

  final _pendingStorage = <String, Map<String, String?>>{};
  Timer? _flushTimer;
  Future<void>? _flushing;

  @override
  Future<BridgeResponse> fetch(String pluginId, BridgeRequest request) {
    final site = siteOf(pluginId);
    return http.send(
      request,
      pluginId: pluginId,
      extraHeadersFor: (url) async =>
          site != null && SessionStore.isUnderSite(url.host, site) ? sessions.headersFor(pluginId, url) : const {},
    );
  }

  @override
  Future<String> decodeText(Uint8List bytes, String encoding) async => text.decodeText(bytes, encoding);

  @override
  Future<Map<String, String>> readStorage(String pluginId) async {
    final stored = await db.pluginDataDao.readStorage(pluginId);
    _pendingStorage[pluginId]?.forEach((k, v) => v == null ? stored.remove(k) : stored[k] = v);
    return stored;
  }

  @override
  void writeStorage(String pluginId, String key, String? itemJson) {
    (_pendingStorage[pluginId] ??= {})[key] = itemJson;
    _flushTimer ??= Timer(storageFlushDelay, () => unawaited(flush()));
  }

  /// Writes pending plugin storage changes (one transaction per plugin).
  Future<void> flush() async {
    _flushTimer?.cancel();
    _flushTimer = null;
    await _flushing;
    if (_pendingStorage.isEmpty) return;
    final batch = Map.of(_pendingStorage);
    _pendingStorage.clear();
    _flushing = Future.wait([
      for (final e in batch.entries) db.pluginDataDao.writeStorage(e.key, e.value),
    ]);
    await _flushing;
    _flushing = null;
  }

  @override
  Future<WebStorageSnapshot> readWebStorage(String pluginId) async {
    final w = await db.pluginDataDao.readWebStorage(pluginId);
    return WebStorageSnapshot(localStorage: w.local, sessionStorage: w.session);
  }

  Future<void> dispose() async {
    await flush();
    http.close();
  }
}
