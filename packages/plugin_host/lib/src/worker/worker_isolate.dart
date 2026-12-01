// Code that runs inside the plugin worker isolate.
import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import '../engine/js_engine.dart';
import '../runtime/plugin_bridge.dart';
import '../runtime/plugin_runtime.dart';
import 'worker_protocol.dart';

/// Settings for the worker isolate; sent to it at spawn.
final class WorkerConfig {
  const WorkerConfig({
    required this.engineFactory,
    this.memoryLimitBytes = defaultMemoryLimitBytes,
    this.syncTimeout = const Duration(seconds: 10),
    this.idleTimeout = const Duration(minutes: 5),
  });

  final JsEngineFactory engineFactory;
  final int memoryLimitBytes;
  final Duration syncTimeout;

  /// Runtimes unused for this long are disposed (code is kept; they restart on demand).
  final Duration idleTimeout;
}

/// Worker entry point: `[SendPort toMain, WorkerConfig config]`.
void workerMain(List<Object?> args) {
  final toMain = args[0]! as SendPort;
  final config = args[1]! as WorkerConfig;
  final inbox = ReceivePort();
  final worker = _Worker(toMain, config);
  inbox.listen((message) {
    if (message is ShutdownRequest) {
      worker.dispose();
      inbox.close();
      Isolate.exit();
    }
    worker.handle(message as ToWorker);
  });
  toMain.send(WorkerReady(inbox.sendPort));
}

final class _Plugin {
  _Plugin(this.code, this.context);
  final String code;

  /// Kept current (storage mirrored from writes) so a recycled runtime starts
  /// from the plugin's latest state.
  PluginRuntimeContext context;
  PluginRuntime? runtime;
  Future<void>? starting;
  int active = 0;
  DateTime lastUsed = DateTime.now();
}

final class _Worker {
  _Worker(this.toMain, this.config) {
    _sweeper = Timer.periodic(_sweepEvery(config.idleTimeout), (_) => _evictIdle());
  }

  final SendPort toMain;
  final WorkerConfig config;
  final _plugins = <String, _Plugin>{};
  final _bridgeCalls = <int, Completer<Object?>>{};
  var _nextBridgeId = 0;
  late final Timer _sweeper;

  static Duration _sweepEvery(Duration idle) =>
      idle < const Duration(minutes: 1) ? idle : const Duration(minutes: 1);

  void handle(ToWorker message) {
    switch (message) {
      case LoadRequest():
        _load(message);
      case CallRequest():
        _call(message);
      case UnloadRequest(:final pluginId):
        _plugins.remove(pluginId)?.runtime?.dispose();
      case StorageUpdate(:final pluginId, :final key, :final itemJson):
        final p = _plugins[pluginId];
        if (p == null) return;
        _mirrorStorage(p, key, itemJson);
        p.runtime?.updateStorage(key, itemJson);
      case WebStorageUpdate(:final pluginId, :final localStorage, :final sessionStorage):
        final p = _plugins[pluginId];
        if (p == null) return;
        p.context = PluginRuntimeContext(
            pluginId: pluginId, storage: p.context.storage,
            localStorage: localStorage, sessionStorage: sessionStorage);
        p.runtime?.setWebStorage(localStorage: localStorage, sessionStorage: sessionStorage);
      case BridgeResult(:final bridgeId, :final value, :final error):
        final c = _bridgeCalls.remove(bridgeId);
        if (c == null) return;
        error == null ? c.complete(value) : c.completeError(BridgeException(error));
      case ShutdownRequest():
        break; // handled by workerMain
    }
  }

  Future<void> _load(LoadRequest req) async {
    _plugins.remove(req.pluginId)?.runtime?.dispose();
    final plugin = _plugins[req.pluginId] = _Plugin(req.code, req.context);
    final started = _start(req.pluginId, plugin);
    // Calls arriving while loading wait for this start instead of starting another.
    plugin.starting = started.then<void>((_) {}, onError: (_) {}).whenComplete(() => plugin.starting = null);
    try {
      final meta = await started;
      toMain.send(CallResult(req.id, meta));
    } catch (e, s) {
      _plugins.remove(req.pluginId)?.runtime?.dispose();
      toMain.send(_failure(req.id, e, s));
    }
  }

  /// Starts [plugin]'s runtime and loads its code; returns the metadata.
  Future<Map<String, Object?>> _start(String pluginId, _Plugin plugin) async {
    final runtime = PluginRuntime.start(
      bridge: _ForwardingBridge(this, pluginId),
      context: plugin.context,
      engineFactory: config.engineFactory,
      memoryLimitBytes: config.memoryLimitBytes,
      syncTimeout: config.syncTimeout,
      onConsole: (level, message) => toMain.send(WorkerLog(pluginId, level, message)),
    );
    try {
      final meta = await runtime.load(plugin.code);
      plugin.runtime = runtime;
      return meta;
    } catch (_) {
      runtime.dispose();
      rethrow;
    }
  }

  Future<void> _call(CallRequest req) async {
    final plugin = _plugins[req.pluginId];
    if (plugin == null) {
      toMain.send(CallFailure(req.id, FailureKind.internal, 'StateError', 'Plugin is not loaded'));
      return;
    }
    plugin.active++;
    try {
      if (plugin.runtime == null) {
        // Recycled or evicted: restart, sharing one start between concurrent calls.
        await (plugin.starting ??= _start(req.pluginId, plugin).whenComplete(() => plugin.starting = null));
      }
      final runtime = plugin.runtime;
      if (runtime == null) throw StateError('Plugin failed to start');
      try {
        toMain.send(CallResult(req.id, await runtime.call(req.method, req.args)));
      } on JsEngineException catch (e) {
        if (_isFatal(e) && identical(plugin.runtime, runtime)) {
          // Leaked state could keep it unusable: recycle on next call.
          plugin.runtime = null;
          runtime.dispose();
        }
        rethrow;
      }
    } catch (e, s) {
      toMain.send(_failure(req.id, e, s));
    } finally {
      plugin.active--;
      plugin.lastUsed = DateTime.now();
    }
  }

  void _evictIdle() {
    final cutoff = DateTime.now().subtract(config.idleTimeout);
    for (final p in _plugins.values) {
      if (p.runtime != null && p.active == 0 && p.lastUsed.isBefore(cutoff)) {
        p.runtime!.dispose();
        p.runtime = null;
      }
    }
  }

  Future<Object?> bridgeCall(BridgeCall Function(int bridgeId) build) {
    final id = _nextBridgeId++;
    final completer = _bridgeCalls[id] = Completer<Object?>();
    toMain.send(build(id));
    return completer.future;
  }

  void storageWrite(String pluginId, String key, String? itemJson) {
    final p = _plugins[pluginId];
    if (p != null) _mirrorStorage(p, key, itemJson);
    toMain.send(StorageWrite(pluginId, key, itemJson));
  }

  void _mirrorStorage(_Plugin p, String key, String? itemJson) {
    final storage = Map<String, String>.of(p.context.storage);
    itemJson == null ? storage.remove(key) : storage[key] = itemJson;
    p.context = PluginRuntimeContext(
        pluginId: p.context.pluginId, storage: storage,
        localStorage: p.context.localStorage, sessionStorage: p.context.sessionStorage);
  }

  void dispose() {
    _sweeper.cancel();
    for (final p in _plugins.values) {
      p.runtime?.dispose();
    }
    _plugins.clear();
  }

  static bool _isFatal(JsEngineException e) => _kindOf(e) != FailureKind.script;

  static FailureKind _kindOf(JsEngineException e) {
    final m = e.message.toLowerCase();
    if (m.contains('out of memory')) return FailureKind.outOfMemory;
    if (m.contains('interrupted')) return FailureKind.interrupted;
    return FailureKind.script;
  }

  static CallFailure _failure(int id, Object e, StackTrace s) => switch (e) {
        JsEngineException() => CallFailure(id, _kindOf(e), e.name, e.message, stack: e.stack),
        _ => CallFailure(id, FailureKind.internal, e.runtimeType.toString(), e.toString(), stack: s.toString()),
      };
}

/// A host-side failure reported back into the worker.
final class BridgeException implements Exception {
  const BridgeException(this.message);
  final String message;
  @override
  String toString() => message;
}

final class _ForwardingBridge implements PluginBridge {
  _ForwardingBridge(this._worker, this._pluginId);
  final _Worker _worker;
  final String _pluginId;

  @override
  Future<BridgeResponse> fetch(BridgeRequest request) async =>
      await _worker.bridgeCall((id) => BridgeFetch(id, _pluginId, request)) as BridgeResponse;

  @override
  Future<String> decodeText(Uint8List bytes, String encoding) async =>
      await _worker.bridgeCall((id) => BridgeDecode(id, _pluginId, bytes, encoding)) as String;

  @override
  void storageSet(String key, String itemJson) => _worker.storageWrite(_pluginId, key, itemJson);

  @override
  void storageDelete(String key) => _worker.storageWrite(_pluginId, key, null);
}
