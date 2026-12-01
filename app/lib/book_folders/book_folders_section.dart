import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services.dart';
import 'book_folders.dart';

final bookFoldersProvider = StreamProvider<List<BookFolderInfo>>((ref) => ref.watch(servicesProvider).bookFolders.watch());

/// The book folders at the top of Browse > Repositories: one record each
/// (on or off, edit, delete), and Add book folder.
class BookFoldersSection extends ConsumerWidget {
  const BookFoldersSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final folders = ref.watch(bookFoldersProvider).value ?? const <BookFolderInfo>[];
    final service = ref.read(servicesProvider).bookFolders;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(
        key: const ValueKey('add-book-folder'),
        // As wide as the buttons that lead the rows below it, so the icons and text line up.
        leading: const SizedBox(width: 48, child: Icon(Icons.create_new_folder_outlined)),
        title: const Text('Add book folder'),
        subtitle: const Text('Novels from a folder of EPUB files, one subfolder per novel, on this device or a WebDAV server'),
        onTap: () => addBookFolder(context, ref),
      ),
      for (final f in folders)
        // Only the switch turns it on or off; a tap elsewhere on the row does nothing.
        ListTile(
          key: ValueKey('book-folder-${f.id}'),
          title: Text(f.name),
          subtitle: Text(f.where, maxLines: 2, overflow: TextOverflow.ellipsis),
          trailing: Switch(
            value: f.enabled,
            onChanged: (on) async {
              if (!await service.setEnabled(f.id, on) && on && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${f.name} stays off until you choose a folder')));
              }
            },
          ),
          leading: PopupMenuButton<String>(
            tooltip: 'Book folder options',
            onSelected: (choice) => _menu(context, ref, f, choice),
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'rename', child: Text('Rename')),
              PopupMenuItem(value: 'location', child: Text(f.kind == BookFolderKind.webdav ? 'Edit server' : 'Choose another folder')),
              const PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ),
      const Divider(height: 1),
    ]);
  }

  Future<void> _menu(BuildContext context, WidgetRef ref, BookFolderInfo f, String choice) async {
    final service = ref.read(servicesProvider).bookFolders;
    switch (choice) {
      case 'rename':
        final name = await _askName(context, title: 'Rename book folder', initial: f.name);
        if (name != null) await service.rename(f.id, name);
      case 'location':
        if (f.kind == BookFolderKind.webdav) {
          if (context.mounted) await showDialog<void>(context: context, builder: (_) => WebDavDialog(existing: f));
        } else {
          await service.changeDeviceFolder(f.id);
        }
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text('Delete ${f.name}?'),
            content: const Text('The app forgets this folder and what it read of its files. Nothing is deleted from the folder, '
                'and your library, progress and downloads stay; its novels can\'t be opened until you add the folder again.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
            ],
          ),
        );
        if (ok == true) await service.delete(f.id);
    }
  }
}

/// Asks where the new book folder is, then for its details.
Future<void> addBookFolder(BuildContext context, WidgetRef ref) async {
  final kind = await showDialog<BookFolderKind>(
    context: context,
    builder: (c) => SimpleDialog(
      title: const Text('Add book folder'),
      children: [
        SimpleDialogOption(
          onPressed: () => Navigator.pop(c, BookFolderKind.device),
          child: const ListTile(leading: Icon(Icons.phone_android), title: Text('On this device'), subtitle: Text('A folder on this device or its storage')),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(c, BookFolderKind.webdav),
          child: const ListTile(leading: Icon(Icons.dns_outlined), title: Text('WebDAV server'), subtitle: Text('A NAS or server, by its https:// address')),
        ),
      ],
    ),
  );
  if (kind == null || !context.mounted) return;
  if (kind == BookFolderKind.webdav) {
    await showDialog<void>(context: context, builder: (_) => const WebDavDialog());
    return;
  }
  final name = await _askName(context, title: 'Name this folder', initial: 'Books');
  if (name == null || !context.mounted) return;
  final id = await ref.read(servicesProvider).bookFolders.addDevice(name);
  if (id == null && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Not added: no folder was chosen')));
  }
}

Future<String?> _askName(BuildContext context, {required String title, required String initial}) async {
  final name = await showDialog<String>(context: context, builder: (_) => _NameDialog(title: title, initial: initial));
  return (name == null || name.trim().isEmpty) ? null : name.trim();
}

/// Asks for a book folder's name; owns its text field's controller.
class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, required this.initial});
  final String title, initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: TextField(
          controller: _controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Name', hintText: "Shown as the source's name"),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, _controller.text), child: const Text('OK')),
        ],
      );
}

/// Adding a WebDAV book folder, or changing one ([existing]). The address
/// and login are checked before anything is saved.
class WebDavDialog extends ConsumerStatefulWidget {
  const WebDavDialog({super.key, this.existing});
  final BookFolderInfo? existing;

  @override
  ConsumerState<WebDavDialog> createState() => _WebDavDialogState();
}

class _WebDavDialogState extends ConsumerState<WebDavDialog> {
  late final _name = TextEditingController(text: widget.existing?.name ?? 'NAS');
  late final _address = TextEditingController(text: widget.existing?.location ?? '');
  late final _user = TextEditingController(text: widget.existing?.username ?? '');
  final _password = TextEditingController();
  var _checking = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _address, _user, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Give the folder a name.');
      return;
    }
    setState(() {
      _checking = true;
      _error = null;
    });
    final service = ref.read(servicesProvider).bookFolders;
    final existing = widget.existing;
    final WebDavResult result;
    if (existing == null) {
      result = await service.addWebDav(_name.text, _address.text, username: _user.text, password: _password.text);
    } else {
      // An empty password field keeps the saved one.
      result = await service.editWebDav(existing.id,
          name: _name.text, address: _address.text, username: _user.text, password: _password.text.isEmpty ? null : _password.text);
    }
    if (!mounted) return;
    if (result.ok) {
      Navigator.pop(context);
    } else {
      setState(() {
        _checking = false;
        _error = result.message ?? 'That didn\'t work (${result.status.name}).';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return AlertDialog(
      title: Text(editing ? 'Edit server' : 'WebDAV server'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'Name', hintText: 'Shown as the source\'s name')),
          TextField(
            controller: _address,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Address', hintText: 'https://nas.example.com/books/'),
          ),
          TextField(controller: _user, autocorrect: false, decoration: const InputDecoration(labelText: 'User name (optional)')),
          TextField(
            controller: _password,
            obscureText: true,
            autocorrect: false,
            decoration: InputDecoration(labelText: 'Password (optional)', helperText: editing && widget.existing!.username != null ? 'Leave empty to keep the saved one' : null),
          ),
          const SizedBox(height: 12),
          Text('One subfolder per novel, one EPUB per volume. The app only reads; a read-only account is best.',
              style: Theme.of(context).textTheme.bodySmall),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, key: const ValueKey('webdav-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ]),
      ),
      actions: [
        TextButton(onPressed: _checking ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(
          onPressed: _checking ? null : _save,
          child: _checking ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(editing ? 'Save' : 'Add'),
        ),
      ],
    );
  }
}
