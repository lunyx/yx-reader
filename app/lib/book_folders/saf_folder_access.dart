import 'dart:typed_data';

import 'package:saf_stream/saf_stream.dart';
import 'package:saf_util/saf_util.dart';

import 'folder_access.dart';

/// Android: the Storage Access Framework. The picked folder is a document-tree
/// URI whose permission is kept across launches; children are listed and read
/// through it, so no storage permission is needed and nothing is copied.
class SafFolderAccess implements FolderAccess {
  final _util = SafUtil();
  final _stream = SafStream();

  @override
  Future<PickedFolder?> pick() async {
    final dir = await _util.pickDirectory(writePermission: false, persistablePermission: true);
    return dir == null ? null : PickedFolder(id: dir.uri, display: readablePath(dir.uri, dir.name));
  }

  /// "primary:Books/Novels" from a tree URI, else [fallback].
  static String readablePath(String uri, String fallback) {
    final tree = RegExp(r'/tree/([^/]+)').firstMatch(uri)?.group(1);
    if (tree == null) return fallback;
    final decoded = Uri.decodeComponent(tree);
    return decoded.isEmpty ? fallback : decoded;
  }

  @override
  Future<bool> canOpen(String folderId) async {
    try {
      return await _util.hasPersistedPermission(folderId) && await _util.exists(folderId, true);
    } on Object {
      return false;
    }
  }

  @override
  Future<List<FolderEntry>> list(String folderId) async => [
        for (final f in await _util.list(folderId))
          FolderEntry(
            id: f.uri,
            name: f.name,
            isDir: f.isDir,
            size: f.isDir ? -1 : f.length,
            // 0 is "unknown" in this API.
            modified: f.lastModified > 0 ? DateTime.fromMillisecondsSinceEpoch(f.lastModified, isUtc: true) : null,
          ),
      ];

  /// The plugin reads through JNI calls that run on this isolate and block it
  /// until they return (a whole file in one call, or a whole stream in one go),
  /// which froze the screen. Reads here are pulled in pieces of this size with a
  /// turn of the event loop between them, so a big file never holds the screen for long.
  static const piece = 1024 * 1024;

  @override
  Future<Uint8List> readRange(String fileId, int start, int count) =>
      readInPieces(start, count, (s, c) => _stream.readFileBytes(fileId, start: s, count: c));

  /// [count] bytes from [start] read through [read] in pieces of [piece], yielding between them; stops at the end of the file.
  static Future<Uint8List> readInPieces(int start, int count, Future<Uint8List> Function(int start, int count) read) async {
    if (count <= piece) return read(start, count);
    final out = BytesBuilder(copy: false);
    for (var done = 0; done < count; done += piece) {
      final want = count - done < piece ? count - done : piece;
      final got = await read(start + done, want);
      out.add(got);
      if (got.length < want) break; // the end of the file
      await Future<void>.delayed(Duration.zero);
    }
    return out.takeBytes();
  }

  @override
  Stream<List<int>> openRead(String fileId) async* {
    final session = await _stream.startReadCustomFileStream(fileId, bufferSize: piece);
    try {
      yield* pullChunks(() => _stream.readCustomFileStreamChunk(session));
    } finally {
      await _stream.endReadCustomFileStream(session);
    }
  }

  /// Chunks from [next] (null or empty at the end), with a turn of the event loop after each.
  static Stream<List<int>> pullChunks(Future<Uint8List?> Function() next) async* {
    while (true) {
      final chunk = await next();
      if (chunk == null || chunk.isEmpty) return;
      yield chunk;
      await Future<void>.delayed(Duration.zero);
    }
  }
}
