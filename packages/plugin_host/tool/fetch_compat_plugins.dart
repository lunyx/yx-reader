// Downloads the current published builds of the compatibility-suite plugins
// listed in test/compat/plugins/plugins.json and records their versions.
// After updating, re-record: tool/record_compat.sh
import 'dart:convert';
import 'dart:io';

Future<void> main() async {
  final dir = Directory('test/compat/plugins');
  final manifestFile = File('${dir.path}/plugins.json');
  final manifest = jsonDecode(manifestFile.readAsStringSync()) as Map<String, dynamic>;
  final client = HttpClient();
  Future<String> get(String url) async {
    final res = await (await client.getUrl(Uri.parse(url))).close();
    if (res.statusCode != 200) throw StateError('$url: HTTP ${res.statusCode}');
    return res.transform(utf8.decoder).join();
  }

  final index = (jsonDecode(await get(manifest['index'] as String)) as List).cast<Map<String, dynamic>>();
  for (final p in (manifest['plugins'] as List).cast<Map<String, dynamic>>()) {
    final entry = index.firstWhere((e) => e['id'] == p['id'], orElse: () => throw StateError('${p['id']} not in index'));
    final url = (entry['url'] as String).replaceAll('[', '%5B').replaceAll(']', '%5D');
    File('${dir.path}/${p['file']}').writeAsStringSync(await get(url));
    p['version'] = entry['version'];
    p['url'] = entry['url'];
    stdout.writeln('${p['id']} ${entry['version']}');
  }
  client.close();
  manifestFile.writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(manifest)}\n');
}
