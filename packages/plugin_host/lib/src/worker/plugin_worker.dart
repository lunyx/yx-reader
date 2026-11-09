import 'dart:async';
import 'dart:isolate';

import '../runtime/plugin_bridge.dart';
import '../runtime/plugin_runtime.dart';
import 'worker_isolate.dart';
import 'worker_protocol.dart';

export 'worker_isolate.dart' show WorkerConfig;
export 'worker_protocol.dart' show FailureKind;

/// What the worker needs from the main isolate.
abstract interface class WorkerHost {
  Future<BridgeResponse> fetch(String pluginId, BridgeRequest request);
  Future<String> decodeText(String pluginId, List<int> bytes, String encoding);
  void writeStorage(String pluginId, String key, String? itemJson);
  void log(String pluginId, String level, String message);
}

/// A failed worker request.
final class WorkerFailure implements Exception {
  const WorkerFailure(this.kind, this.name, this.message, {this.stack, this.workerDied = false});
  final FailureKind kind;
  final String name;
  final String message;
  final String? stack;

  /// The worker isolate exited; it must be respawned.
  final bool workerDied;

  @override
  String toString() => 'WorkerFailure($kind, $name: $message)';
}

/// Main-isolate handle to a plugin worker isolate, which runs one JS runtime
/// per loaded plugin. Requests are async and may interleave.
final class PluginWorker {
  PluginWorker._(this._host, this._isolate, this._inbox, this._exitPort);

  static Future<PluginWorker> spawn(WorkerHost host, WorkerConfig config) async {
    final inbox = ReceivePort();
    final exitPort = ReceivePort();
    final isolate = await Isolate.spawn(workerMain, [inbox.sendPort, config],
        onExit: exitPort.sendPort, errorsAreFatal: true, debugName: 'plugin-worker');
    final worker = PluginWorker._(host, isolate, inbox, exitPort);
    final ready = Completer<void>();
    inbox.listen((m) => worker._onMessage(m as FromWorker, ready));
    exitPort.listen((_) => worker._onExit());
    await ready.future;
    return worker;
  }

  final WorkerHost _host;
  final Isolate _isolate;
  final ReceivePort _inbox;
  final ReceivePort _exitPort;
  late final SendPort _toWorker;
  final _pending = <int, Completer<Object?>>{};
  var _nextId = 0;
  var _alive = true;
  final _exited = Completer<void>();

  bool get isAlive => _alive;

  /// Completes when the worker isolate exits (crash or [dispose]).
  Future<void> get exited => _exited.future;

  /// Starts a runtime for [pluginId] and loads [code]; returns plugin metadata JSON.
  Future<Map<String, Object?>> load(String pluginId, String code, PluginRuntimeContext context) async =>
      await _request((id) => LoadRequest(id, pluginId, code, context)) as Map<String, Object?>;

  /// Calls a plugin method; returns its decoded JSON result.
  Future<Object?> call(String pluginId, String method, List<Object?> args) =>
      _request((id) => CallRequest(id, pluginId, method, args));

  void unload(String pluginId) => _send(UnloadRequest(pluginId));

  void updateStorage(String pluginId, String key, String? itemJson) =>
      _send(StorageUpdate(pluginId, key, itemJson));

  void setWebStorage(String pluginId, {Object? localStorage, Object? sessionStorage}) =>
      _send(WebStorageUpdate(pluginId, localStorage, sessionStorage));

  Future<void> dispose() async {
    if (!_alive) return;
    _send(const ShutdownRequest());
    await exited.timeout(const Duration(seconds: 5), onTimeout: () => _isolate.kill(priority: Isolate.immediate));
  }

  Future<Object?> _request(ToWorker Function(int id) build) {
    if (!_alive) {
      return Future.error(const WorkerFailure(FailureKind.internal, 'StateError', 'Worker is not running', workerDied: true));
    }
    final id = _nextId++;
    final completer = _pending[id] = Completer<Object?>();
    _toWorker.send(build(id));
    return completer.future;
  }

  void _send(ToWorker message) {
    if (_alive) _toWorker.send(message);
  }

  void _onMessage(FromWorker message, Completer<void> ready) {
    switch (message) {
      case WorkerReady(:final port):
        _toWorker = port;
        ready.complete();
      case CallResult(:final id, :final value):
        _pending.remove(id)?.complete(value);
      case CallFailure(:final id, :final kind, :final name, :final message, :final stack):
        _pending.remove(id)?.completeError(WorkerFailure(kind, name, message, stack: stack));
      case BridgeFetch(:final bridgeId, :final pluginId, :final request):
        _answer(bridgeId, () => _host.fetch(pluginId, request));
      case BridgeDecode(:final bridgeId, :final pluginId, :final bytes, :final encoding):
        _answer(bridgeId, () => _host.decodeText(pluginId, bytes, encoding));
      case StorageWrite(:final pluginId, :final key, :final itemJson):
        _host.writeStorage(pluginId, key, itemJson);
      case WorkerLog(:final pluginId, :final level, :final message):
        _host.log(pluginId, level, message);
    }
  }

  void _answer(int bridgeId, Future<Object?> Function() run) {
    Future.sync(run).then(
      (value) => _send(BridgeResult(bridgeId, value: value)),
      onError: (Object e) => _send(BridgeResult(bridgeId, error: e.toString())),
    );
  }

  void _onExit() {
    _alive = false;
    _inbox.close();
    _exitPort.close();
    final pending = Map.of(_pending);
    _pending.clear();
    for (final c in pending.values) {
      c.completeError(const WorkerFailure(FailureKind.internal, 'WorkerExited', 'Plugin worker stopped', workerDied: true));
    }
    if (!_exited.isCompleted) _exited.complete();
  }
}
