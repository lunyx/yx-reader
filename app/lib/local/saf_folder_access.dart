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

  @override
  Future<Uint8List> readRange(String fileId, int start, int count) => _stream.readFileBytes(fileId, start: start, count: count);

  @override
  Stream<List<int>> openRead(String fileId) async* {
    yield* await _stream.readFileStream(fileId);
  }
}
