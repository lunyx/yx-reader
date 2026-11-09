import 'dart:typed_data';

import 'package:jsf/jsf.dart';

import 'js_engine.dart';

/// [JsEngine] backed by `package:jsf` (QuickJS). The only file that imports jsf.
final class JsfEngine implements JsEngine {
  JsfEngine(JsEngineOptions options)
      : _js = JsRuntime(
          options: JsRuntimeOptions(
            memoryLimitBytes: options.memoryLimitBytes,
            timeout: options.syncTimeout,
            onConsole: options.onConsole == null
                ? null
                : (e) => options.onConsole!(e.level, e.arguments.join(' ')),
            onUnhandledRejection: (e) => options.onConsole
                ?.call('error', 'Unhandled promise rejection: ${e.name}: ${e.message}'),
            onError: (e) =>
                options.onConsole?.call('error', 'Uncaught ${e.name}: ${e.message}'),
          ),
        ) {
    _js.registerFunction('__yx_host', (args) async {
      final bytes = args.length > 2 ? args[2] : null;
      final reply = await options.onHostCall(
        args[0] as String,
        args[1] as String,
        bytes is Uint8List ? bytes : null,
      );
      return <String, Object?>{'json': reply.json, 'bytes': reply.bytes};
    });
  }

  final JsRuntime _js;

  @override
  void evaluate(String source, {required String name}) {
    try {
      _js.eval(source, filename: name);
    } on JsException catch (e) {
      throw _convert(e);
    }
  }

  @override
  Future<String> evaluateJson(String expression) async {
    try {
      final result = await _js.evalAsync(
        'Promise.resolve($expression)'
        '.then((v) => JSON.stringify(v === undefined ? null : v))',
      );
      if (result is! String) {
        throw const JsEngineException('TypeError', 'Result is not JSON-serializable');
      }
      return result;
    } on JsException catch (e) {
      throw _convert(e);
    }
  }

  @override
  void dispose() => _js.dispose();

  static JsEngineException _convert(JsException e) =>
      JsEngineException(e.name, e.message, stack: e.stack);
}
