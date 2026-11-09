import 'dart:convert';
import 'dart:typed_data';

import 'package:plugin_host/plugin_host.dart';

/// In-memory [HostServices] with canned HTTP responses.
class FakeServices implements HostServices {
  final Map<String, BridgeResponse Function(BridgeRequest)> routes = {};
  final List<(String, BridgeRequest)> requests = [];
  final Map<String, Map<String, String>> storage = {};
  final Map<String, WebStorageSnapshot> webStorage = {};

  void onText(String url, String body, {int status = 200}) => routes[url] =
      (r) => BridgeResponse(status: status, url: url, body: Uint8List.fromList(utf8.encode(body)));

  @override
  Future<BridgeResponse> fetch(String pluginId, BridgeRequest request) async {
    requests.add((pluginId, request));
    final route = routes[request.url];
    if (route == null) throw StateError('connection refused: ${request.url}');
    return route(request);
  }

  @override
  Future<String> decodeText(Uint8List bytes, String encoding) async => latin1.decode(bytes);

  @override
  Future<Map<String, String>> readStorage(String pluginId) async => Map.of(storage[pluginId] ?? {});

  @override
  void writeStorage(String pluginId, String key, String? itemJson) {
    final s = storage.putIfAbsent(pluginId, () => {});
    itemJson == null ? s.remove(key) : s[key] = itemJson;
  }

  @override
  Future<WebStorageSnapshot> readWebStorage(String pluginId) async =>
      webStorage[pluginId] ?? const WebStorageSnapshot();
}
