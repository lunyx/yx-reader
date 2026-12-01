import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:plugin_host/plugin_host.dart';
import 'package:plugin_services/plugin_services.dart';

/// Covers cached on disk, keyed by URL: shown instantly after the first
/// download (also offline). Fetched through the plugin HTTP client, so the
/// app's user agent, cookies and a plugin's image headers apply. Trimmed to
/// [maxBytes], least recently used first.
class CoverCache {
  CoverCache({required this.dir, required this.http, this.maxBytes = 200 * 1024 * 1024});

  final Directory dir;
  final PluginHttpClient http;

  /// Reads a cover that is inside a book folder's book ("epub-image:…"); set by the app.
  Future<Uint8List> Function(String ref)? bookImageBytes;
  final int maxBytes;
  final _present = <String>{}; // file names known to exist
  final _inFlight = <String, Future<File?>>{};

  /// Lists what's on disk so cached covers can be shown on the first frame.
  Future<void> warm() async {
    if (!await dir.exists()) {
      await dir.create(recursive: true);
      return;
    }
    await for (final e in dir.list()) {
      if (e is File) _present.add(e.uri.pathSegments.last);
    }
  }

  static String _nameFor(String url) {
    // Two 32-bit FNV-1a variants -> 16 hex chars; collisions are negligible here.
    var a = 0x811c9dc5, b = 0x01000193 ^ 0x5bd1e995;
    for (final c in url.codeUnits) {
      a = ((a ^ c) * 0x01000193) & 0xffffffff;
      b = ((b ^ c) * 0x01000197) & 0xffffffff;
    }
    return '${a.toRadixString(16).padLeft(8, '0')}${b.toRadixString(16).padLeft(8, '0')}';
  }

  File _file(String url) => File('${dir.path}/${_nameFor(url)}');

  /// The cached file for [url] if it's known to be on disk (no I/O).
  File? cachedSync(String url) => _present.contains(_nameFor(url)) ? _file(url) : null;

  /// The cover file for [url], downloading it if needed. Null if it can't be fetched.
  Future<File?> get(String url, {Map<String, String> headers = const {}, String? pluginId}) {
    final cached = cachedSync(url);
    if (cached != null) {
      unawaited(cached.setLastModified(DateTime.now()).catchError((_) {})); // recency for trimming
      return Future.value(cached);
    }
    return _inFlight[url] ??= _download(url, headers, pluginId).whenComplete(() {
      _inFlight.remove(url); // block body: returning the removed future would make it await itself
    });
  }

  Future<File?> _download(String url, Map<String, String> headers, String? pluginId) async {
    try {
      if (url.startsWith('epub-image:')) {
        final bytes = await bookImageBytes?.call(url);
        if (bytes == null || bytes.isEmpty) return null;
        final file = _file(url);
        await file.writeAsBytes(bytes, flush: true);
        _present.add(_nameFor(url));
        return file;
      }
      final res = await http.send(
        BridgeRequest(url: url, method: 'GET', headers: {'accept': 'image/avif,image/webp,image/*,*/*;q=0.8', ...headers}),
        pluginId: pluginId,
      );
      if (res.status != 200 || res.body.isEmpty || !_looksLikeImage(res.body, res.headers['content-type'])) return null;
      final file = _file(url);
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsBytes(res.body, flush: true);
      await tmp.rename(file.path);
      _present.add(_nameFor(url));
      return file;
    } catch (_) {
      return null;
    }
  }

  static bool _looksLikeImage(Uint8List b, String? type) {
    if (type != null && type.startsWith('image/')) return true;
    if (b.length < 12) return false;
    final jpeg = b[0] == 0xFF && b[1] == 0xD8;
    final png = b[0] == 0x89 && b[1] == 0x50;
    final gif = b[0] == 0x47 && b[1] == 0x49;
    final webp = b[8] == 0x57 && b[9] == 0x45 && b[10] == 0x42 && b[11] == 0x50;
    return jpeg || png || gif || webp;
  }

  /// Bytes used by cached covers.
  Future<int> sizeBytes() async {
    if (!await dir.exists()) return 0;
    var total = 0;
    await for (final e in dir.list()) {
      if (e is File) total += await e.length();
    }
    return total;
  }

  /// Deletes every cached cover (they're downloaded again when shown).
  Future<void> clear() async {
    _present.clear();
    if (!await dir.exists()) return;
    await for (final e in dir.list()) {
      try {
        await e.delete();
      } on FileSystemException {
        // In use or already gone.
      }
    }
  }

  /// Deletes least recently used covers until the cache fits [maxBytes].
  Future<void> trim() async {
    if (!await dir.exists()) return;
    final files = <(File, FileStat)>[];
    await for (final e in dir.list()) {
      if (e is File) files.add((e, await e.stat()));
    }
    var total = files.fold<int>(0, (n, f) => n + f.$2.size);
    if (total <= maxBytes) return;
    files.sort((a, b) => a.$2.modified.compareTo(b.$2.modified));
    for (final (file, stat) in files) {
      if (total <= maxBytes) break;
      try {
        await file.delete();
        _present.remove(file.uri.pathSegments.last);
        total -= stat.size;
      } catch (_) {}
    }
  }
}
