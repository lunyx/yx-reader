import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:plugin_services/plugin_services.dart';
import 'package:storage/storage.dart';

import '../core/image_size.dart';
import '../core/app_log.dart';

/// Chapter images. Shown from here when a copy is saved, else fetched (a web
/// address through the plugin's HTTP client, or a book's image through the
/// book folders) and kept in memory for a while. Images of saved chapters are
/// kept as files, named by a hash of where they came from, stored once and
/// shared between chapters; an image no chapter uses any more is deleted.
class ImageStore {
  ImageStore({required this.db, required this.dir, required this.http, required this.log, this.maxMemoryBytes = 32 * 1024 * 1024});

  final AppDatabase db;
  final Directory dir;
  final PluginHttpClient http;
  final AppLog log;
  final int maxMemoryBytes;

  /// Reads an image inside a book folder's book ("epub-image:…"); set by the app.
  Future<Uint8List> Function(String ref)? bookImageBytes;

  final _memory = <String, Uint8List>{}; // insertion order: most recently used last
  var _memoryBytes = 0;
  final _inFlight = <String, Future<Uint8List?>>{};

  static String keyOf(String src) => sha256.convert(src.codeUnits).toString().substring(0, 40);

  File _file(String key) => File('${dir.path}/$key');

  static bool isBookImageRef(String src) => src.startsWith('epub-image:');

  /// The image's bytes: a saved copy, else fetched now. Null if it can't be had.
  Future<Uint8List?> load(String src, {String? pluginId}) {
    final key = keyOf(src);
    final cached = _memory.remove(key);
    if (cached != null) return Future.value(_memory[key] = cached);
    return _inFlight[key] ??= _load(key, src, pluginId).whenComplete(() {
      _inFlight.remove(key); // block body: returning the removed future would make it await itself
    });
  }

  Future<Uint8List?> _load(String key, String src, String? pluginId) async {
    final file = _file(key);
    if (await file.exists()) {
      final bytes = await file.readAsBytes();
      _remember(key, bytes);
      return bytes;
    }
    final bytes = await _fetch(src, pluginId);
    if (bytes != null) _remember(key, bytes);
    return bytes;
  }

  void _remember(String key, Uint8List bytes) {
    _memory[key] = bytes;
    _memoryBytes += bytes.length;
    while (_memoryBytes > maxMemoryBytes && _memory.length > 1) {
      _memoryBytes -= _memory.remove(_memory.keys.first)!.length;
    }
  }

  Future<Uint8List?> _fetch(String src, String? pluginId) async {
    try {
      if (isBookImageRef(src)) return await bookImageBytes?.call(src);
      final res = await http.send(
        BridgeRequest(url: src, method: 'GET', headers: const {'accept': 'image/avif,image/webp,image/*,*/*;q=0.8'}),
        pluginId: pluginId,
      );
      if (res.status != 200 || res.body.isEmpty) return null;
      final type = res.headers['content-type'];
      if (!(type != null && type.startsWith('image/')) && imageSize(res.body) == null) return null;
      return res.body;
    } on Object catch (e) {
      log.debug(LogSource.reader, 'Image $src could not be fetched: $e');
      return null;
    }
  }

  /// Keeps the images of a saved chapter: fetches those not saved yet, stores
  /// each once, and links them to the chapter. Images that can't be fetched are
  /// skipped (they are tried again when the chapter is opened). Returns how many are saved.
  Future<int> saveFor(String novelId, String chapterPath, Iterable<String> sources, {String? pluginId}) async {
    final keys = <String>[];
    for (final src in sources.toSet()) {
      final key = keyOf(src);
      if (await db.downloadsDao.savedImageOf(key) == null || !await _file(key).exists()) {
        final bytes = await load(src, pluginId: pluginId);
        if (bytes == null) continue;
        await dir.create(recursive: true);
        final tmp = File('${_file(key).path}.tmp');
        await tmp.writeAsBytes(bytes, flush: true);
        await tmp.rename(_file(key).path);
        await db.downloadsDao.recordImage(key, bytes.length);
      }
      keys.add(key);
    }
    if (keys.isNotEmpty) await db.downloadsDao.linkImages(novelId, chapterPath, keys);
    return keys.length;
  }

  /// Deletes images no saved chapter uses. Returns how many.
  Future<int> sweep() async {
    final unused = await db.downloadsDao.unlinkedImages();
    for (final i in unused) {
      try {
        await _file(i.key).delete();
      } on FileSystemException {
        // already gone
      }
      _memoryBytes -= _memory.remove(i.key)?.length ?? 0;
    }
    if (unused.isNotEmpty) await db.downloadsDao.removeImages(unused.map((i) => i.key));
    return unused.length;
  }

  /// Stray files (no entry, older than [minAge], so a save in progress is safe)
  /// and entries whose file is gone. Returns (files, entries).
  Future<({int files, int entries})> cleanStray({Duration minAge = const Duration(minutes: 10)}) async {
    final known = {for (final i in await db.downloadsDao.allImages()) i.key};
    var files = 0, entries = 0;
    if (await dir.exists()) {
      final cutoff = DateTime.now().subtract(minAge);
      await for (final e in dir.list()) {
        if (e is! File) continue;
        final name = e.uri.pathSegments.last;
        if (known.contains(name) || (await e.lastModified()).isAfter(cutoff)) continue;
        await e.delete();
        files++;
      }
    }
    final missing = [for (final k in known) if (!await _file(k).exists()) k];
    if (missing.isNotEmpty) {
      await db.downloadsDao.removeImages(missing);
      entries = missing.length;
    }
    return (files: files, entries: entries);
  }
}
