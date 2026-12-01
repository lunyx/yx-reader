import 'dart:convert';

import '../engine/default_engine.dart';
import '../engine/js_engine.dart';
import 'plugin_bridge.dart';
import 'runtime_bundle.g.dart';

/// State a plugin runtime starts with.
final class PluginRuntimeContext {
  const PluginRuntimeContext({
    required this.pluginId,
    this.storage = const {},
    this.localStorage,
    this.sessionStorage,
  });

  final String pluginId;

  /// Persisted `@libs/storage` items: key -> item JSON as written by `storageSet`.
  final Map<String, String> storage;

  /// Web storage captured by the in-app WebView (JSON-compatible values).
  final Object? localStorage;
  final Object? sessionStorage;

  Map<String, Object?> toJson() => {
        'pluginId': pluginId,
        'storage': storage,
        'localStorage': localStorage,
        'sessionStorage': sessionStorage,
      };
}

/// One JS runtime running one plugin: the runtime bundle, the plugin's code,
/// and calls into it. Engine-agnostic. Results are raw JSON values; turning
/// them into validated models is the caller's job.
///
/// Must be used from the isolate that created it.
final class PluginRuntime {
  PluginRuntime._(this._engine);

  /// Starts a runtime: creates an engine, evaluates the runtime bundle and
  /// initialises it with [context]. Throws [JsEngineException] on failure.
  factory PluginRuntime.start({
    required PluginBridge bridge,
    required PluginRuntimeContext context,
    JsEngineFactory engineFactory = defaultJsEngineFactory,
    int memoryLimitBytes = defaultMemoryLimitBytes,
    Duration syncTimeout = const Duration(seconds: 10),
    ConsoleHandler? onConsole,
  }) {
    final engine = engineFactory(JsEngineOptions(
      onHostCall: hostCallFor(bridge),
      onConsole: onConsole,
      memoryLimitBytes: memoryLimitBytes,
      syncTimeout: syncTimeout,
    ));
    try {
      engine.evaluate(runtimeBundle, name: 'yx-runtime.js');
      engine.evaluate('__yx.init(${_lit(jsonEncode(context.toJson()))})', name: 'yx-init.js');
      return PluginRuntime._(engine);
    } catch (_) {
      engine.dispose();
      rethrow;
    }
  }

  final JsEngine _engine;
  bool _disposed = false;

  /// Evaluates plugin code the way LNReader does and returns its metadata
  /// (`id`, `name`, `site`, `version`, `filters`, `pluginSettings`, `methods`…).
  Future<Map<String, Object?>> load(String code) async =>
      jsonDecode(await _engine.evaluateJson('__yx.load(${_lit(code)})'))
          as Map<String, Object?>;

  /// Calls a plugin method (`popularNovels`, `searchNovels`, `parseNovel`,
  /// `parsePage`, `parseChapter`, `resolveUrl`) with JSON-compatible [args].
  Future<Object?> call(String method, List<Object?> args) async => jsonDecode(
      await _engine.evaluateJson('__yx.call(${_lit(method)}, ${_lit(jsonEncode(args))})'));

  /// Applies a storage change made outside the plugin (e.g. the settings
  /// screen). [itemJson] null deletes the key.
  void updateStorage(String key, String? itemJson) => _engine.evaluate(
      '__yx.storageUpdate(${_lit(key)}, ${itemJson == null ? 'null' : _lit(itemJson)})',
      name: 'yx-storage.js');

  /// Replaces the captured web storage the plugin sees.
  void setWebStorage({Object? localStorage, Object? sessionStorage}) => _engine.evaluate(
      '__yx.setWebStorage(${_lit(jsonEncode({'localStorage': localStorage, 'sessionStorage': sessionStorage}))})',
      name: 'yx-webstorage.js');

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _engine.dispose();
  }

  /// A JS string literal (JSON is valid JS since ES2019).
  static String _lit(String s) => jsonEncode(s);
}
