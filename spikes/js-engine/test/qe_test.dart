import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:quickjs_engine/quickjs/quickjs_runtime2.dart';
import 'host.dart';

final root = Platform.environment['BENCH_ROOT'] ?? Directory.current.path;
String read(String p) => File('$root/$p').readAsStringSync();

const textPolyfill = r'''
if (typeof TextDecoder === 'undefined') globalThis.TextDecoder = class { decode(b) { if (!(b instanceof ArrayBuffer)) b = b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength); return __host_utf8_decode(b); } };
if (typeof TextEncoder === 'undefined') globalThis.TextEncoder = class { encode(s) { return new Uint8Array(__host_utf8_encode(String(s))); } };
''';

class Engine {
  Engine({int timeoutMs = 10000, int memoryLimit = 256 << 20})
      : rt = QuickJsRuntime2(timeout: timeoutMs, memoryLimit: memoryLimit);
  final QuickJsRuntime2 rt;
  late final JSInvokable _set = rt.evaluate('(k, v) => { globalThis[k] = v; }').rawResult as JSInvokable;
  void setGlobal(String k, Object v) => _set.invoke([k, v]);
  dynamic eval(String code) {
    final r = rt.evaluate(code);
    if (r.isError) throw Exception(r.stringResult);
    return r.rawResult;
  }
  Future<dynamic> evalAsync(String code) async {
    final v = eval(code);
    if (v is! Future) return v;
    var done = false; Object? res; Object? err;
    v.then((x) { res = x; done = true; }, onError: (e) { err = e; done = true; });
    while (!done) { rt.executePendingJob(); await Future.delayed(const Duration(milliseconds: 1)); }
    if (err != null) throw Exception('$err');
    return res;
  }
}

Future<Map<String, Object?>> runPlugin(String key, String file) async {
  final http = FixtureHttp(Directory('$root/fixtures/http/$key'));
  final js = Engine();
  final out = <String, Object?>{};
  js.setGlobal('__host_fetch', (String url, String method, dynamic headers, dynamic body) =>
      http.fetch(url, method, headers as Map, body as Uint8List?));
  js.setGlobal('__host_utf8_decode', (dynamic b) => utf8.decode(b as Uint8List, allowMalformed: true));
  js.setGlobal('__host_utf8_encode', (String s) => Uint8List.fromList(utf8.encode(s)));
  final sw = Stopwatch()..start();
  js.eval(textPolyfill);
  js.eval(read('jsbundle/poly.out.js'));
  js.eval(read('jsbundle/libs.js'));
  out['bundle_ms'] = sw.elapsedMilliseconds;
  js.eval(read('prelude.js'));
  sw.reset();
  js.setGlobal('__code', read('fixtures/plugins/$file'));
  out['meta'] = js.eval('JSON.stringify(__loadPlugin("$key", __code))');
  out['load_ms'] = sw.elapsedMilliseconds;
  final p = '__plugins["$key"]';
  sw.reset();
  final popular = jsonDecode(await js.evalAsync('$p.popularNovels(1, {showLatestNovels: false, filters: __defaultFilters($p)}).then(JSON.stringify)')) as List;
  out['popular_ms'] = sw.elapsedMilliseconds; out['popular_count'] = popular.length;
  sw.reset();
  final novel = jsonDecode(await js.evalAsync('$p.parseNovel(${jsonEncode(popular.first['path'])}).then(JSON.stringify)')) as Map;
  out['novel_ms'] = sw.elapsedMilliseconds; out['novel_name'] = novel['name'];
  final chapters = novel['chapters'] as List; out['chapter_count'] = chapters.length;
  sw.reset();
  final text = await js.evalAsync('$p.parseChapter(${jsonEncode(chapters.first['path'])})') as String;
  out['chapter_ms'] = sw.elapsedMilliseconds; out['chapter_chars'] = text.length;
  out['live_requests'] = http.liveRequests;
  js.rt.dispose();
  return out;
}

void main() {
  test('AllNovelFull', () async => print('ANF ${await runPlugin('anf', 'anf.js')}'));
  test('Wuxia World', () async => print('WW ${await runPlugin('wuxiaworld', 'wuxiaworld.js')}'));
  test('background isolate', () async {
    print('ANF in isolate ${await Isolate.run(() => runPlugin('anf', 'anf.js'))}');
    print('WW in isolate ${await Isolate.run(() => runPlugin('wuxiaworld', 'wuxiaworld.js'))}');
  });
  test('interrupts runaway JS', () {
    final js = Engine(timeoutMs: 300);
    final sw = Stopwatch()..start();
    final r = js.rt.evaluate('for(;;){}');
    print('isError=${r.isError} after ${sw.elapsedMilliseconds}ms (${r.stringResult}); usable: ${js.rt.evaluate('1+1').stringResult}');
    expect(r.isError, isTrue);
    js.rt.dispose();
  });
  test('memory limit', () {
    final js = Engine(memoryLimit: 32 << 20);
    final r = js.rt.evaluate('const a=[]; for(;;) a.push("x".repeat(1e5)+Math.random())');
    print('isError=${r.isError} (${r.stringResult}); usable: ${js.rt.evaluate('2+2').stringResult}');
    expect(r.isError, isTrue);
    js.rt.dispose();
  });
}
