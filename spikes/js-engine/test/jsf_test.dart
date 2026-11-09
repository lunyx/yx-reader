import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:jsf/jsf.dart';
import 'host.dart';

final root = Platform.environment['BENCH_ROOT'] ?? Directory.current.path;
String read(String p) => File('$root/$p').readAsStringSync();

Future<Map<String, Object?>> runPlugin(String key, String file) async {
  final http = FixtureHttp(Directory('$root/fixtures/http/$key'));
  final js = JsRuntime(options: JsRuntimeOptions(
    memoryLimitBytes: 256 * 1024 * 1024,
    timeout: const Duration(seconds: 10),
    onConsole: (e) => print('[js] ${e.arguments}'),
  ));
  final out = <String, Object?>{};
  final sw = Stopwatch()..start();
  js.registerFunction('__host_fetch', (args) => http.fetch(args[0] as String, args[1] as String, args[2] as Map, args[3] as Uint8List?));
  js.eval(read('jsbundle/libs.js'));
  out['bundle_ms'] = sw.elapsedMilliseconds;
  js.eval(read('prelude.js'));
  sw.reset();
  out['meta'] = js.call('__loadPlugin', [key, read('fixtures/plugins/$file')]);
  out['load_ms'] = sw.elapsedMilliseconds;
  final p = '__plugins["$key"]';
  sw.reset();
  final popular = await js.evalAsync('$p.popularNovels(1, {showLatestNovels: false, filters: __defaultFilters($p)})') as List;
  out['popular_ms'] = sw.elapsedMilliseconds; out['popular_count'] = popular.length;
  final novelPath = (popular.first as Map)['path'];
  sw.reset();
  final novel = await js.evalAsync('$p.parseNovel(${_q(novelPath)})') as Map;
  out['novel_ms'] = sw.elapsedMilliseconds; out['novel_name'] = novel['name'];
  final chapters = novel['chapters'] as List; out['chapter_count'] = chapters.length;
  sw.reset();
  final text = await js.evalAsync('$p.parseChapter(${_q((chapters.first as Map)['path'])})') as String;
  out['chapter_ms'] = sw.elapsedMilliseconds; out['chapter_chars'] = text.length;
  out['live_requests'] = http.liveRequests;
  js.dispose();
  return out;
}

String _q(Object? s) => '"${s.toString().replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';

void main() {
  test('AllNovelFull', () async => print('ANF ${await runPlugin('anf', 'anf.js')}'), timeout: const Timeout(Duration(minutes: 2)));
  test('Wuxia World (fetchProto, binary bodies)', () async => print('WW ${await runPlugin('wuxiaworld', 'wuxiaworld.js')}'), timeout: const Timeout(Duration(minutes: 2)));
  test('runs in a background isolate', () async {
    final r = await Isolate.run(() => runPlugin('anf', 'anf.js'));
    print('ANF in isolate $r');
    final w = await Isolate.run(() => runPlugin('wuxiaworld', 'wuxiaworld.js'));
    print('WW in isolate $w');
  });
  test('interrupts runaway JS', () {
    final js = JsRuntime(options: const JsRuntimeOptions(timeout: Duration(milliseconds: 300)));
    final sw = Stopwatch()..start();
    expect(() => js.eval('for(;;){}'), throwsA(anything));
    print('interrupted after ${sw.elapsedMilliseconds}ms; runtime still usable: ${js.eval('1+1')}');
    js.dispose();
  });
  test('memory limit', () {
    final js = JsRuntime(options: const JsRuntimeOptions(memoryLimitBytes: 32 * 1024 * 1024));
    expect(() => js.eval('const a=[]; for(;;) a.push("x".repeat(1e5)+Math.random())'), throwsA(anything));
    print('memory limit enforced; usable: ${js.eval('2+2')}');
    js.dispose();
  });
}
