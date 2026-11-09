import 'dart:convert';
import 'dart:typed_data';

import '../engine/js_engine.dart';

/// An HTTP request made by a plugin.
final class BridgeRequest {
  const BridgeRequest({
    required this.url,
    required this.method,
    required this.headers,
    this.body,
    this.followRedirects = true,
  });

  final String url;
  final String method;

  /// Lower-case header names, as set by the plugin. The host's HTTP client
  /// adds the User-Agent, cookies and mirrored session credentials.
  final Map<String, String> headers;
  final Uint8List? body;
  final bool followRedirects;
}

/// The response handed back to a plugin.
final class BridgeResponse {
  const BridgeResponse({
    required this.status,
    required this.url,
    required this.body,
    this.statusText = '',
    this.headers = const {},
    this.redirected = false,
  });

  final int status;
  final String statusText;

  /// Final URL after redirects.
  final String url;
  final Map<String, String> headers;
  final bool redirected;
  final Uint8List body;
}

/// What one plugin runtime needs from the app. In production the plugin
/// worker implements it by forwarding to the main isolate's host services;
/// tests use fakes.
abstract interface class PluginBridge {
  /// Performs a request. Throw for network failures (connection, TLS,
  /// timeout); HTTP error statuses are normal responses.
  Future<BridgeResponse> fetch(BridgeRequest request);

  /// Decodes [bytes] using a WHATWG encoding label other than UTF-8 (e.g. `gbk`).
  Future<String> decodeText(Uint8List bytes, String encoding);

  /// Persists one `@libs/storage` item (write-behind; ordering per plugin must be kept).
  void storageSet(String key, String itemJson);

  /// Removes one `@libs/storage` item.
  void storageDelete(String key);
}

/// Translates the JS host protocol (`__yx_host(op, json, bytes)`, see
/// js/src/host.js) into [PluginBridge] calls. Keep op names in sync with JS.
HostCall hostCallFor(PluginBridge bridge) {
  return (op, jsonArgs, bytes) async {
    final args = jsonDecode(jsonArgs) as Map<String, Object?>;
    switch (op) {
      case 'fetch':
        final response = await bridge.fetch(BridgeRequest(
          url: args['url']! as String,
          method: args['method']! as String,
          headers: (args['headers']! as Map<String, Object?>).cast<String, String>(),
          body: bytes,
          followRedirects: args['redirect'] != 'manual',
        ));
        return HostReply(
          json: jsonEncode({
            'status': response.status,
            'statusText': response.statusText,
            'url': response.url,
            'headers': response.headers,
            'redirected': response.redirected,
          }),
          bytes: response.body,
        );
      case 'text.decode':
        final text = await bridge.decodeText(bytes ?? Uint8List(0), args['encoding']! as String);
        return HostReply(json: jsonEncode({'text': text}));
      case 'storage.set':
        bridge.storageSet(args['key']! as String, args['item']! as String);
        return const HostReply();
      case 'storage.delete':
        bridge.storageDelete(args['key']! as String);
        return const HostReply();
      default:
        throw UnsupportedError('Unknown host op "$op"');
    }
  };
}
