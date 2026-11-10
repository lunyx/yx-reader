/// Runs LNReader-compatible JavaScript plugins behind a typed Dart API.
///
/// Most apps only need [PluginHost] and implement [HostServices].
library;

export 'src/engine/js_engine.dart';
export 'src/host/errors.dart';
export 'src/host/host_services.dart';
export 'src/host/json_read.dart' show tidyInline;
export 'src/host/models.dart';
export 'src/host/plugin_host.dart';
export 'src/host/plugin_metadata.dart';
export 'src/runtime/plugin_bridge.dart' show BridgeRequest, BridgeResponse, PluginBridge;
export 'src/runtime/plugin_runtime.dart';
export 'src/runtime/runtime_licenses.g.dart' show runtimeLicenses;
