// Messages between PluginWorker (main isolate) and the worker isolate. Both
// isolates run the same program, so these classes can be sent directly.
import 'dart:isolate';
import 'dart:typed_data';

import '../runtime/plugin_bridge.dart';
import '../runtime/plugin_runtime.dart';

sealed class ToWorker {
  const ToWorker();
}

final class LoadRequest extends ToWorker {
  const LoadRequest(this.id, this.pluginId, this.code, this.context);
  final int id;
  final String pluginId;
  final String code;
  final PluginRuntimeContext context;
}

final class CallRequest extends ToWorker {
  const CallRequest(this.id, this.pluginId, this.method, this.args);
  final int id;
  final String pluginId;
  final String method;
  final List<Object?> args;
}

final class UnloadRequest extends ToWorker {
  const UnloadRequest(this.pluginId);
  final String pluginId;
}

final class StorageUpdate extends ToWorker {
  const StorageUpdate(this.pluginId, this.key, this.itemJson);
  final String pluginId;
  final String key;
  final String? itemJson;
}

final class WebStorageUpdate extends ToWorker {
  const WebStorageUpdate(this.pluginId, this.localStorage, this.sessionStorage);
  final String pluginId;
  final Object? localStorage;
  final Object? sessionStorage;
}

/// Answer to a [BridgeCall]: exactly one of [value] / [error] is set.
final class BridgeResult extends ToWorker {
  const BridgeResult(this.bridgeId, {this.value, this.error});
  final int bridgeId;
  final Object? value; // BridgeResponse or String
  final String? error;
}

final class ShutdownRequest extends ToWorker {
  const ShutdownRequest();
}

sealed class FromWorker {
  const FromWorker();
}

final class WorkerReady extends FromWorker {
  const WorkerReady(this.port);
  final SendPort port;
}

final class CallResult extends FromWorker {
  const CallResult(this.id, this.value);
  final int id;

  /// Decoded JSON.
  final Object? value;
}

enum FailureKind {
  /// Plugin JS threw.
  script,

  /// JS ran too long without yielding.
  interrupted,

  /// JS heap exhausted.
  outOfMemory,

  /// Anything else (bad request, internal error).
  internal,
}

final class CallFailure extends FromWorker {
  const CallFailure(this.id, this.kind, this.name, this.message, {this.stack});
  final int id;
  final FailureKind kind;
  final String name;
  final String message;
  final String? stack;
}

sealed class BridgeCall extends FromWorker {
  const BridgeCall(this.bridgeId, this.pluginId);
  final int bridgeId;
  final String pluginId;
}

final class BridgeFetch extends BridgeCall {
  const BridgeFetch(super.bridgeId, super.pluginId, this.request);
  final BridgeRequest request;
}

final class BridgeDecode extends BridgeCall {
  const BridgeDecode(super.bridgeId, super.pluginId, this.bytes, this.encoding);
  final Uint8List bytes;
  final String encoding;
}

final class StorageWrite extends FromWorker {
  const StorageWrite(this.pluginId, this.key, this.itemJson);
  final String pluginId;
  final String key;
  final String? itemJson;
}

final class WorkerLog extends FromWorker {
  const WorkerLog(this.pluginId, this.level, this.message);
  final String pluginId;
  final String level;
  final String message;
}
