// Runs real published plugin builds against recorded (redacted) site
// responses. Re-record with tool/record_compat.sh; update plugin builds with
// `dart run tool/fetch_compat_plugins.dart`.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_host/plugin_host.dart';

import 'support/recording_services.dart';

final _root = 'test/compat';

void main() {
  final manifest = jsonDecode(File('$_root/plugins/plugins.json').readAsStringSync()) as Map<String, dynamic>;
  for (final p in (manifest['plugins'] as List).cast<Map<String, dynamic>>()) {
    final id = p['id'] as String;
    final recordings = Directory('$_root/recordings/$id');
    final skip = compatMode == CompatMode.replay && !recordings.existsSync()
        ? 'No recordings for $id; run tool/record_compat.sh $id'
        : null;

    test('$id ${p['version']}: browse, open a novel, read a chapter', () async {
      final services = RecordingServices(recordings, compatMode);
      final host = await PluginHost.start(services: services);
      addTearDown(() async {
        await host.dispose();
        services.close();
      });
      final meta = await host.load(PluginSource(id: id, code: File('$_root/plugins/${p['file']}').readAsStringSync()));
      expect(meta.version, p['version'], reason: 'plugins.json is out of sync with the plugin build');

      final novels = await host.popularNovels(id, 1);
      expect(novels, isNotEmpty, reason: 'popular list');
      expect(novels.every((n) => n.path.isNotEmpty && n.name.isNotEmpty), isTrue);

      final novel = await host.parseNovel(id, novels.first.path);
      expect(novel.name, isNotEmpty);
      expect(novel.chapters, isNotEmpty, reason: 'chapter list');

      final html = await host.parseChapter(id, novel.chapters.first.path);
      expect(html.trim(), isNotEmpty, reason: 'chapter text');
      expect(services.missing, isEmpty);

      services.commit(); // record mode only; reached only if everything passed
      printOnFailure('${novels.length} novels; "${novel.name}" has ${novel.chapters.length} chapters');
    }, skip: skip, timeout: const Timeout(Duration(minutes: 3)));
  }
}
