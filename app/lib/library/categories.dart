import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:storage/storage.dart';

import '../core/services.dart';
import 'library_screen.dart';

final categoriesProvider =
    StreamProvider<List<CategoryRow>>((ref) => ref.watch(servicesProvider).db.categoriesDao.watchCategories());

/// Library novels per category id (novels in none are not counted here).
Map<String, int> categoryCounts(List<LibraryNovel> library) {
  final counts = <String, int>{};
  for (final l in library) {
    for (final id in l.categoryIds) {
      counts[id] = (counts[id] ?? 0) + 1;
    }
  }
  return counts;
}

/// Whether [name] is taken by another category (ignoring case and spaces).
bool categoryNameTaken(String name, List<CategoryRow> all, {String? exceptId}) {
  final wanted = name.trim().toLowerCase();
  return all.any((c) => c.id != exceptId && c.name.trim().toLowerCase() == wanted);
}

/// Adds a category, or edits [category]: its name, whether library updates skip
/// it, and (when editing) deleting it.
Future<void> showCategoryDialog(BuildContext context, WidgetRef ref, {CategoryRow? category}) {
  final dao = ref.read(servicesProvider).db.categoriesDao;
  final all = ref.read(categoriesProvider).value ?? const <CategoryRow>[];
  final count = category == null ? 0 : categoryCounts(ref.read(libraryProvider).value ?? const [])[category.id] ?? 0;
  return showDialog<void>(
    context: context,
    builder: (_) => _CategoryDialog(
      category: category,
      all: all,
      novelCount: count,
      onSave: (name, exclude) async {
        if (category == null) {
          await dao.createCategory(name, excludeFromUpdates: exclude);
        } else {
          if (name != category.name) await dao.renameCategory(category.id, name);
          if (exclude != category.excludeFromUpdates) await dao.setExcludeFromUpdates(category.id, exclude);
        }
      },
      onDelete: category == null ? null : () => dao.deleteCategory(category.id),
    ),
  );
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog({required this.category, required this.all, required this.novelCount, required this.onSave, required this.onDelete});
  final CategoryRow? category;
  final List<CategoryRow> all;
  final int novelCount;
  final Future<void> Function(String name, bool exclude) onSave;
  final Future<void> Function()? onDelete;

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  late final _name = TextEditingController(text: widget.category?.name ?? '');
  late var _exclude = widget.category?.excludeFromUpdates ?? false;

  String? get _error {
    final n = _name.text.trim();
    if (n.isEmpty) return null;
    return categoryNameTaken(n, widget.all, exceptId: widget.category?.id) ? 'There is already a category with this name' : null;
  }

  bool get _valid => _name.text.trim().isNotEmpty && _error == null;

  Future<void> _delete() async {
    final c = widget.category!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Delete ${c.name}?'),
        content: Text(widget.novelCount == 0
            ? 'No novels are in this category.'
            : '${widget.novelCount} novel${widget.novelCount == 1 ? '' : 's'} stay${widget.novelCount == 1 ? 's' : ''} in your library, in Default.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    await widget.onDelete!();
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.category == null ? 'New category' : 'Edit category'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: 'Name', errorText: _error),
            onChanged: (_) => setState(() {}),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Skip in library updates'),
            subtitle: const Text('Novels in it are not checked for new chapters'),
            value: _exclude,
            onChanged: (v) => setState(() => _exclude = v),
          ),
        ]),
        actions: [
          if (widget.onDelete != null)
            TextButton(
              onPressed: _delete,
              style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
              child: const Text('Delete'),
            ),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: !_valid
                ? null
                : () async {
                    await widget.onSave(_name.text.trim(), _exclude);
                    if (context.mounted) Navigator.pop(context);
                  },
            child: const Text('Save'),
          ),
        ],
      );
}

/// Manage categories: add, rename, reorder, skip in updates, delete.
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider).value ?? const <CategoryRow>[];
    final counts = categoryCounts(ref.watch(libraryProvider).value ?? const []);
    final dao = ref.read(servicesProvider).db.categoriesDao;
    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showCategoryDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('New category'),
      ),
      body: categories.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No categories yet. Novels you add go to Default.\n\nCategories group your library, and one can be skipped in library updates (for Dropped or Archive, say).',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ReorderableListView.builder(
              // Room for the button and the navigation bar.
              padding: EdgeInsets.only(bottom: 88 + MediaQuery.paddingOf(context).bottom),
              itemCount: categories.length,
              onReorderItem: (from, to) {
                final ids = [for (final c in categories) c.id];
                ids.insert(to, ids.removeAt(from));
                dao.reorderCategories(ids);
              },
              itemBuilder: (_, i) {
                final c = categories[i];
                final n = counts[c.id] ?? 0;
                return ListTile(
                  key: ValueKey(c.id),
                  title: Text(c.name),
                  subtitle: Text('$n novel${n == 1 ? '' : 's'}${c.excludeFromUpdates ? ' · skipped in updates' : ''}'),
                  trailing: const Icon(Icons.drag_handle),
                  onTap: () => showCategoryDialog(context, ref, category: c),
                );
              },
            ),
    );
  }
}
