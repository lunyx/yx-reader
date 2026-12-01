import 'dart:convert';
import 'dart:typed_data';

import 'package:plugin_host/plugin_host.dart';

typedef Responder = BridgeResponse Function(BridgeRequest request);

/// In-memory [PluginBridge]: canned responses by URL, records everything.
class FakeBridge implements PluginBridge {
  final Map<String, Responder> routes = {};
  final List<BridgeRequest> requests = [];
  final List<(String op, String key, String? item)> storageOps = [];

  void on(String url, Responder responder) => routes[url] = responder;

  void onText(String url, String body, {int status = 200, Map<String, String> headers = const {}}) =>
      on(url, (r) => BridgeResponse(
          status: status, url: url, headers: headers, body: Uint8List.fromList(utf8.encode(body))));

  @override
  Future<BridgeResponse> fetch(BridgeRequest request) async {
    requests.add(request);
    final responder = routes[request.url];
    if (responder == null) throw StateError('network error: no route for ${request.url}');
    return responder(request);
  }

  @override
  Future<String> decodeText(Uint8List bytes, String encoding) async {
    switch (encoding.toLowerCase()) {
      case 'latin1' || 'iso-8859-1':
        return latin1.decode(bytes);
      case 'gbk': // tests only need a stand-in that proves the bridge was used
        return 'decoded-as-gbk:${bytes.length}';
      default:
        throw UnsupportedError(encoding);
    }
  }

  @override
  void storageSet(String key, String itemJson) => storageOps.add(('set', key, itemJson));

  @override
  void storageDelete(String key) => storageOps.add(('delete', key, null));
}

/// A plugin source in the shape published plugins compile to.
String pluginSource({String id = 'test.plugin', String body = ''}) => '''
$body
exports.default = Object.assign({
  id: '$id', name: 'Test Plugin', site: 'https://example.com/', version: '1.0.0', icon: 'icon.png',
  popularNovels: async () => [], searchNovels: async () => [],
  parseNovel: async (path) => ({ path, name: 'n', chapters: [] }),
  parseChapter: async () => '',
}, typeof overrides === 'undefined' ? {} : overrides);
''';
