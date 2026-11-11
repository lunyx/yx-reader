import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart' as selector;

import 'saf_folder_access.dart';

/// A file or folder inside the chosen folder. [id] is what the platform needs
/// to reach it again (a path, or an Android document URI); callers only pass
/// it back.
class FolderEntry {
  const FolderEntry({required this.id, required this.name, required this.isDir, this.size = -1, this.modified, this.changed});
  final String id;
  final String name;
  final bool isDir;

  /// Bytes; -1 when the platform doesn't say.
  final int size;

  /// Null when the platform doesn't say.
  final DateTime? modified;

  /// The file system's changed time (where it means that); null otherwise.
  final DateTime? changed;
}

/// The folder the user picked, to be stored.
class PickedFolder {
  const PickedFolder({required this.id, required this.display});
  final String id;

  /// Shown to the user as the folder's location.
  final String display;
}

/// Reaching the Local source's files, whatever the platform: plain files on
/// Windows, Linux and macOS (unsandboxed), the Storage Access Framework on
/// Android. The scan and the reader only use this.
abstract class FolderAccess {
  /// Asks the user for a folder; null if they cancel. Android keeps the
  /// permission for later launches.
  Future<PickedFolder?> pick();

  /// Whether [folderId] can still be listed (it exists and access is kept).
  Future<bool> canOpen(String folderId);

  /// The folder's direct children (unsorted).
  Future<List<FolderEntry>> list(String folderId);

  /// [count] bytes of a file from [start]; fewer at the end of the file.
  /// Lets a zip be read without loading it whole.
  Future<Uint8List> readRange(String fileId, int start, int count);

  /// The whole file as a stream (for hashing).
  Stream<List<int>> openRead(String fileId);

  /// SAF on Android, plain files elsewhere.
  factory FolderAccess.forPlatform() => Platform.isAndroid ? SafFolderAccess() : FileSystemFolderAccess();
}

/// Plain file access with a native folder picker.
class FileSystemFolderAccess implements FolderAccess {
  @override
  Future<PickedFolder?> pick() async {
    final path = await selector.getDirectoryPath(confirmButtonText: 'Choose');
    return path == null ? null : PickedFolder(id: path, display: path);
  }

  @override
  Future<bool> canOpen(String folderId) => Directory(folderId).exists();

  @override
  Future<List<FolderEntry>> list(String folderId) async {
    final out = <FolderEntry>[];
    await for (final e in Directory(folderId).list(followLinks: true)) {
      final FileStat stat;
      try {
        stat = await e.stat();
      } on FileSystemException {
        continue; // vanished or unreadable: not there as far as a scan is concerned
      }
      if (stat.type != FileSystemEntityType.file && stat.type != FileSystemEntityType.directory) continue;
      final isDir = stat.type == FileSystemEntityType.directory;
      out.add(FolderEntry(
        id: e.path,
        name: e.uri.pathSegments.where((s) => s.isNotEmpty).last,
        isDir: isDir,
        size: isDir ? -1 : stat.size,
        modified: stat.modified,
        // On Windows "changed" is the creation time, which is not used.
        changed: Platform.isWindows ? null : stat.changed,
      ));
    }
    return out;
  }

  @override
  Future<Uint8List> readRange(String fileId, int start, int count) async {
    final f = await File(fileId).open();
    try {
      await f.setPosition(start);
      return await f.read(count);
    } finally {
      await f.close();
    }
  }

  @override
  Stream<List<int>> openRead(String fileId) => File(fileId).openRead();
}
