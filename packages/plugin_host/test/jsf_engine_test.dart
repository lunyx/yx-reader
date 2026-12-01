import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:plugin_host/src/engine/default_engine.dart';

void main() {
  late List<(String, String)> console;
  late List<(String, String, Uint8List?)> hostCalls;

  JsEngine create({
    Future<HostReply> Function(String op, String json, Uint8List? bytes)? onHostCall,
    Duration syncTimeout = const Duration(seconds: 10),
    int memoryLimitBytes = 128 * 1024 * 1024,
  }) {
    console = [];
    hostCalls = [];
    final engine = defaultJsEngineFactory(JsEngineOptions(
      onHostCall: (op, json, bytes) {
        hostCalls.add((op, json, bytes));
        return onHostCall?.call(op, json, bytes) ?? Future.value(const HostReply());
      },
      onConsole: (level, message) => console.add((level, message)),
      syncTimeout: syncTimeout,
      memoryLimitBytes: memoryLimitBytes,
    ));
    addTearDown(engine.dispose);
    return engine;
  }

  test('evaluate and evaluateJson, including promises and undefined', () async {
    final e = create();
    e.evaluate('globalThis.answer = 41;', name: 'setup.js');
    expect(await e.evaluateJson('answer + 1'), '42');
    expect(await e.evaluateJson('Promise.resolve({a: [1, "x"]})'), '{"a":[1,"x"]}');
    expect(await e.evaluateJson('undefined'), 'null');
  });

  test('JS errors become JsEngineException with name, message and stack', () async {
    final e = create();
    expect(() => e.evaluate('null.x', name: 'bad.js'),
        throwsA(isA<JsEngineException>().having((x) => x.name, 'name', 'TypeError')));
    await expectLater(
        e.evaluateJson('(async () => { throw new RangeError("nope"); })()'),
        throwsA(isA<JsEngineException>()
            .having((x) => x.name, 'name', 'RangeError')
            .having((x) => x.message, 'message', 'nope')
            .having((x) => x.stack, 'stack', isNotNull)));
  });

  test('host calls round-trip JSON and bytes in both directions', () async {
    final e = create(onHostCall: (op, json, bytes) async => HostReply(
        json: jsonEncode({'op': op, 'args': jsonDecode(json), 'len': bytes?.length}),
        bytes: Uint8List.fromList([9, 8, 7])));
    final result = await e.evaluateJson('''
      __yx_host('echo', JSON.stringify({x: 1}), new Uint8Array([1, 2, 3, 4]).buffer)
        .then((r) => ({ json: JSON.parse(r.json), bytes: Array.from(new Uint8Array(r.bytes)) }))
    ''');
    expect(jsonDecode(result), {
      'json': {'op': 'echo', 'args': {'x': 1}, 'len': 4},
      'bytes': [9, 8, 7],
    });
    expect(hostCalls.single.$3, [1, 2, 3, 4]);
  });

  test('a failing host call rejects the JS promise', () async {
    final e = create(onHostCall: (op, json, bytes) async => throw StateError('offline'));
    final r = await e.evaluateJson(
        "__yx_host('x', '{}', null).then(() => 'ok', (err) => 'rejected: ' + err.message)");
    expect(jsonDecode(r), contains('offline'));
  });

  test('required globals for the runtime bundle are present', () async {
    final e = create();
    const globals = ['URL', 'URLSearchParams', 'TextEncoder', 'TextDecoder', 'setTimeout',
      'clearTimeout', 'setInterval', 'clearInterval', 'AbortController', 'console'];
    for (final g in globals) {
      expect(await e.evaluateJson('typeof globalThis.$g'), isNot('"undefined"'), reason: g);
    }
  });

  test('runaway JS is interrupted and the engine stays usable', () async {
    final e = create(syncTimeout: const Duration(milliseconds: 200));
    final sw = Stopwatch()..start();
    expect(() => e.evaluate('for (;;) {}', name: 'loop.js'), throwsA(isA<JsEngineException>()));
    expect(sw.elapsed, lessThan(const Duration(seconds: 3)));
    expect(await e.evaluateJson('1 + 1'), '2');
  });

  test('the memory limit is enforced and the engine stays usable', () async {
    final e = create(memoryLimitBytes: 32 * 1024 * 1024);
    expect(() => e.evaluate('{ const a = []; for (;;) a.push("x".repeat(1e5) + Math.random()); }', name: 'oom.js'),
        throwsA(isA<JsEngineException>()));
    expect(await e.evaluateJson('2 + 2'), '4');
  });

  test('console output is forwarded', () async {
    final e = create();
    e.evaluate('console.log("hello", 1); console.warn("careful")', name: 'log.js');
    await pumpEventQueue();
    expect(console, containsAll([('log', 'hello 1'), ('warn', 'careful')]));
  });
}
