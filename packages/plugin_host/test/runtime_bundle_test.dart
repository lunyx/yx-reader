// Fails if js/ was edited without running tool/build_js.sh. Needs no Node.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_host/src/runtime/runtime_bundle.g.dart';

void main() {
  test('runtime bundle is up to date with js/ sources', () {
    // Must match sourceHash() in js/build.mjs.
    final pkg = Directory.current;
    final files = <String>[
      ...Directory('${pkg.path}/js/src')
          .listSync(recursive: true)
          .whereType<File>()
          .map((f) => f.path.substring(pkg.path.length + 1).replaceAll(r'\', '/')),
      'js/package.json',
      'js/package-lock.json',
      'js/build.mjs',
    ]..sort();
    final bytes = <int>[];
    for (final f in files) {
      bytes
        ..addAll(utf8.encode('$f\n'))
        ..addAll(File('${pkg.path}/$f').readAsBytesSync())
        ..addAll(utf8.encode('\n'));
    }
    expect(sha256.convert(bytes).toString(), runtimeBundleSourceHash,
        reason: 'js/ changed: run tool/build_js.sh and commit the result');
  });
}
