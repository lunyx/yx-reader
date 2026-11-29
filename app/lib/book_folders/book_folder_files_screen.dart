import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services.dart';
import '../settings/storage_screen.dart' show formatBytes;
import 'folder_access.dart';
import 'book_folder_source.dart';

/// A book folder's web view: a read-only file navigator. It starts in the
/// book folder and lists everything in each folder, including files that have
/// nothing to do with any novel. You can go down into folders and back up as
/// far as the book folder; files are not opened from here.
class BookFolderFilesScreen extends ConsumerStatefulWidget {
  const BookFolderFilesScreen({super.key, required this.sourceId});

  /// The book folder's id.
  final String sourceId;

  @override
  ConsumerState<BookFolderFilesScreen> createState() => _BookFolderFilesScreenState();
}

class _BookFolderFilesScreenState extends ConsumerState<BookFolderFilesScreen> {
  final _trail = <({String id, String name})>[]; // the book folder first
  List<FolderEntry>? _entries;
  Object? _error;

  late FolderAccess _access;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final folders = ref.read(servicesProvider).bookFolders;
    final f = await folders.byId(widget.sourceId);
    if (!mounted) return;
    if (f == null || !f.enabled || f.location == null) {
      setState(() => _error = BookFolderUnavailable('The book folder "${f?.name ?? 'Book folder'}" is not set up.'));
      return;
    }
    _access = (await folders.sourceFor(widget.sourceId)).access;
    if (!mounted) return;
    _trail.add((id: f.location!, name: f.name));
    await _load();
  }

  Future<void> _load() async {
    setState(() {
      _entries = null;
      _error = null;
    });
    try {
      final here = _trail.last.id;
      // The granted permission is for the chosen folder only; what is inside it is covered by that.
      if (_trail.length == 1 && !await _access.canOpen(here)) throw const BookFolderUnavailable('This folder can\'t be opened. It may have been removed, or access was revoked.');
      final list = await _access.list(here);
      list.sort((a, b) => a.isDir != b.isDir ? (a.isDir ? -1 : 1) : compareNatural(a.name, b.name));
      if (mounted) setState(() => _entries = list);
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _into(FolderEntry dir) {
    _trail.add((id: dir.id, name: dir.name));
    _load();
  }

  void _up() {
    if (_trail.length <= 1) return;
    _trail.removeLast();
    _load();
  }

  static String _date(DateTime t) {
    final l = t.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${l.year}-${two(l.month)}-${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final entries = _entries;
    return PopScope(
      canPop: _trail.length <= 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _up();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_trail.map((t) => t.name).join(' / '), overflow: TextOverflow.ellipsis),
          leading: _trail.length > 1
              ? IconButton(key: const ValueKey('files-up'), icon: const Icon(Icons.arrow_upward), tooltip: 'Up one folder', onPressed: _up)
              : null,
        ),
        body: _error != null
            ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('$_error', textAlign: TextAlign.center)))
            : entries == null
                ? const Center(child: CircularProgressIndicator())
                : entries.isEmpty
                    ? const Center(child: Text('This folder is empty.'))
                    : ListView.builder(
                        itemCount: entries.length,
                        itemBuilder: (_, i) {
                          final e = entries[i];
                          final details = [
                            if (!e.isDir && e.size >= 0) formatBytes(e.size),
                            if (e.modified != null) _date(e.modified!),
                          ].join(' · ');
                          return ListTile(
                            leading: Icon(e.isDir ? Icons.folder_outlined : Icons.insert_drive_file_outlined),
                            title: Text(e.name, maxLines: 2, overflow: TextOverflow.ellipsis),
                            subtitle: details.isEmpty ? null : Text(details),
                            onTap: e.isDir ? () => _into(e) : null,
                          );
                        },
                      ),
      ),
    );
  }
}
