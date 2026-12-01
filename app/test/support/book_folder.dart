import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/book_folders/book_folder_source.dart';

/// Sets up the book folder 'local' (as an install from before several folders
/// were possible has it): asks the device access for the folder, and turns
/// it on. Returns false if the picker was cancelled.
Future<bool> enableLocalFolder(AppServices services, {String name = 'Local'}) async {
  final picked = await services.bookFolders.deviceAccess.pick();
  if (picked == null) return false;
  await services.db.sourcesDao.saveBookFolder(BookFolderCompanion.insert(
    id: localFolderId,
    name: name,
    kind: 'device',
    location: Value(picked.id),
    display: Value(picked.display),
    position: 0,
  ));
  return services.bookFolders.setEnabled(localFolderId, true);
}
