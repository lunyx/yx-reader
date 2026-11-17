import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:path_provider/path_provider.dart';

import 'models.dart';

/// Downloads and unpacks voice models into the app's own folder.
class ModelStore {
  ModelStore(this.root);
  final Directory root;

  static Future<ModelStore> open() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/models')..createSync(recursive: true);
    return ModelStore(dir);
  }

  Directory _folder(ModelSpec m) => Directory('${root.path}/${m.id}');
  File _done(ModelSpec m) => File('${_folder(m).path}/.done');

  bool has(ModelSpec m) => _done(m).existsSync();

  /// Where the unpacked model's files are.
  String dirOf(ModelSpec m) => '${_folder(m).path}/${m.archive}';

  Future<void> remove(ModelSpec m) async {
    if (_folder(m).existsSync()) await _folder(m).delete(recursive: true);
  }

  /// Downloads (reporting 0..1) then unpacks (in the background).
  Future<void> install(ModelSpec m, void Function(String status, double? progress) report) async {
    final folder = _folder(m);
    if (folder.existsSync()) await folder.delete(recursive: true);
    folder.createSync(recursive: true);
    final file = File('${folder.path}/${m.archive}.tar.bz2');
    final client = HttpClient();
    try {
      final request = await client.getUrl(m.url);
      final response = await request.close();
      if (response.statusCode != 200) throw HttpException('HTTP ${response.statusCode}', uri: m.url);
      final total = response.contentLength;
      var got = 0;
      final sink = file.openWrite();
      var lastReport = DateTime.now();
      await for (final chunk in response) {
        sink.add(chunk);
        got += chunk.length;
        if (DateTime.now().difference(lastReport).inMilliseconds > 250) {
          lastReport = DateTime.now();
          report('Downloading ${(got / 1048576).toStringAsFixed(0)} of ${(total / 1048576).toStringAsFixed(0)} MB', total > 0 ? got / total : null);
        }
      }
      await sink.close();
    } finally {
      client.close();
    }
    report('Unpacking (a minute or so)', null);
    await Isolate.run(() => _unpack(file.path, folder.path));
    await file.delete();
    _done(m).writeAsStringSync('ok');
  }
}

void _unpack(String archivePath, String into) {
  final tar = BZip2Decoder().decodeBytes(File(archivePath).readAsBytesSync());
  final files = TarDecoder().decodeBytes(tar);
  for (final f in files) {
    final target = '$into/${f.name}';
    if (f.isFile) {
      File(target)
        ..createSync(recursive: true)
        ..writeAsBytesSync(f.content);
    } else {
      Directory(target).createSync(recursive: true);
    }
  }
}
