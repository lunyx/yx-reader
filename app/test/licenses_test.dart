import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/core/licenses.dart';

void main() {
  test('the plugin runtime licenses reach Flutter\'s licenses page', () async {
    registerBundledLicenses();
    final entries = await LicenseRegistry.licenses.toList();
    final packages = entries.expand((e) => e.packages).toSet();
    expect(packages, containsAll(['LNReader', 'protobufjs (plugin runtime, JS)', 'cheerio (plugin runtime, JS)']));
    final protobuf = entries.firstWhere((e) => e.packages.contains('protobufjs (plugin runtime, JS)'));
    expect(protobuf.paragraphs.map((p) => p.text).join('\n'), contains('Redistribution and use in source and binary forms'));
  });
}
