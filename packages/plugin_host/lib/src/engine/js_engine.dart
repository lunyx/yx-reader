import 'dart:typed_data';

/// Reply from the host to a JS `__yx_host(op, json, bytes)` call.
final class HostReply {
  const HostReply({this.json, this.bytes});

  /// JSON text, or null.
  final String? json;

  /// Binary payload, or null. Arrives in JS as an `ArrayBuffer`.
  final Uint8List? bytes;
}

/// Handles a JS `__yx_host(op, json, bytes)` call. A thrown error rejects the
/// JS promise with an `Error` carrying its message.
typedef HostCall = Future<HostReply> Function(
    String op, String jsonArgs, Uint8List? bytes);

/// Receives JS console output. [level] is `log`, `info`, `warn`, `error` or `debug`.
typedef ConsoleHandler = void Function(String level, String message);

/// Default heap cap for one plugin's JS engine: a safety net against runaway
/// plugins (without it, Android kills the whole app), set far above real use.
/// Wuxia World's chapter list for a 7,000-chapter novel needs ~40 MB, more
/// when logged in, and failed at 128 MB (user, Nov 10 2026).
const defaultMemoryLimitBytes = 1024 * 1024 * 1024;

final class JsEngineOptions {
  const JsEngineOptions({
    required this.onHostCall,
    this.onConsole,
    this.memoryLimitBytes = defaultMemoryLimitBytes,
    this.syncTimeout = const Duration(seconds: 10),
  });

  final HostCall onHostCall;
  final ConsoleHandler? onConsole;

  /// Hard cap on the JS heap. Exceeding it fails the current evaluation.
  final int memoryLimitBytes;

  /// Longest uninterrupted stretch of JS execution before it is interrupted.
  /// Time spent awaiting the host doesn't count.
  final Duration syncTimeout;
}

/// A JS evaluation failed: a thrown error, an interrupt or out of memory.
final class JsEngineException implements Exception {
  const JsEngineException(this.name, this.message, {this.stack});

  final String name;
  final String message;
  final String? stack;

  @override
  String toString() =>
      'JsEngineException: $name: $message${stack == null ? '' : '\n$stack'}';
}

/// The narrow boundary to a JavaScript engine. Only strings and bytes cross it,
/// so any QuickJS binding can implement it in a few hundred lines.
///
/// Contract for implementations:
/// - Before any script runs, `globalThis.__yx_host(op, json, bytes)` exists and
///   returns a Promise of `{json, bytes}` by calling [JsEngineOptions.onHostCall].
///   `bytes` crosses as `ArrayBuffer` (or null) in both directions.
/// - These globals exist: `URL`, `URLSearchParams`, `TextEncoder`,
///   `TextDecoder` (UTF-8), `setTimeout`/`clearTimeout`,
///   `setInterval`/`clearInterval`, `AbortController`, `console`.
/// - [JsEngineOptions.syncTimeout] and [JsEngineOptions.memoryLimitBytes] are
///   enforced; the engine stays usable after either fires.
/// - Instances are used only from the isolate that created them.
abstract interface class JsEngine {
  /// Runs a script for its side effects. Throws [JsEngineException].
  void evaluate(String source, {required String name});

  /// Evaluates [expression], awaits it if it is a Promise, and completes with
  /// the result serialized by `JSON.stringify` inside JS (`undefined` becomes
  /// `null`). Completes with [JsEngineException] on failure.
  Future<String> evaluateJson(String expression);

  /// Releases the engine. It must not be used afterwards.
  void dispose();
}

typedef JsEngineFactory = JsEngine Function(JsEngineOptions options);
