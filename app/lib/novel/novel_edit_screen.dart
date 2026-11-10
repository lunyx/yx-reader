import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:storage/storage.dart';

import '../core/services.dart';
import '../core/widgets.dart';
import '../library/categories.dart';
import '../sources/browse_source_screen.dart' show coverAspectRatio;

/// Whether [text] is usable as a cover address: empty (use the source's cover)
/// or an http(s) address.
bool validCoverAddress(String text) {
  final t = text.trim();
  if (t.isEmpty) return true;
  final uri = Uri.tryParse(t);
  return uri != null && (uri.scheme == 'http' || uri.scheme == 'https') && uri.host.isNotEmpty;
}

/// Edit what is shown for a novel: a title instead of the source's, a cover
/// from an image address, and its categories (pick existing ones or type a
/// new one). Blank title or cover goes back to the source's. The cover is
/// fetched and cached like any other; nothing else is stored.
class NovelEditScreen extends ConsumerStatefulWidget {
  const NovelEditScreen({super.key, required this.novelId});
  final String novelId;

  @override
  ConsumerState<NovelEditScreen> createState() => _NovelEditScreenState();
}

class _NovelEditScreenState extends ConsumerState<NovelEditScreen> {
  NovelRow? _novel;
  final _title = TextEditingController();
  final _cover = TextEditingController();
  final _newCategory = TextEditingController();
  final _selected = <String>{}; // existing category ids
  final _pendingNew = <String>[]; // names typed in, created on Save
  var _loaded = false;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final services = ref.read(servicesProvider);
    final novel = await services.db.libraryDao.novelById(widget.novelId);
    final categories = await services.db.categoriesDao.categoriesOf(widget.novelId);
    if (!mounted) return;
    setState(() {
      _novel = novel;
      _title.text = novel?.customName ?? '';
      _cover.text = novel?.customCover ?? '';
      _selected.addAll(categories);
      _loaded = true;
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _cover.dispose();
    _newCategory.dispose();
    super.dispose();
  }

  /// Adds the typed category: an existing one is selected, a new name waits for Save.
  void _addTyped(List<CategoryRow> existing) {
    final name = _newCategory.text.trim();
    if (name.isEmpty) return;
    final match = existing.where((c) => c.name.trim().toLowerCase() == name.toLowerCase()).firstOrNull;
    setState(() {
      if (match != null) {
        _selected.add(match.id);
      } else if (!_pendingNew.any((n) => n.toLowerCase() == name.toLowerCase())) {
        _pendingNew.add(name);
      }
      _newCategory.clear();
    });
  }

  Future<void> _save() async {
    final novel = _novel;
    if (novel == null || !validCoverAddress(_cover.text)) return;
    setState(() => _saving = true);
    final services = ref.read(servicesProvider);
    final lib = services.db.libraryDao;
    final cats = services.db.categoriesDao;
    await lib.setCustomName(novel.id, _title.text);
    await lib.setCustomCover(novel.id, _cover.text);
    if (novel.inLibrary) {
      final ids = {..._selected};
      for (final name in _pendingNew) {
        ids.add(await cats.ensureCategory(name));
      }
      await cats.setNovelCategories(novel.id, ids);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final novel = _novel;
    final categories = ref.watch(categoriesProvider).value ?? const <CategoryRow>[];
    final text = Theme.of(context).textTheme;
    if (!_loaded) return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
    if (novel == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('This novel is no longer available.')));
    final address = _cover.text.trim();
    final addressOk = validCoverAddress(address);
    final shownCover = address.isNotEmpty && addressOk ? address : novel.cover;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit novel'),
        actions: [
          TextButton(onPressed: _saving || !addressOk ? null : _save, child: const Text('Save')),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(
          controller: _title,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: 'Title',
            hintText: novel.name,
            helperText: "Blank uses the source's title",
            suffixIcon: IconButton(tooltip: "Use the source's title", icon: const Icon(Icons.restart_alt), onPressed: () => setState(_title.clear)),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 84,
            child: AspectRatio(
              aspectRatio: coverAspectRatio,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                // A cover you type in is fetched as it is, not with the source's session.
                child: Cover(key: ValueKey(shownCover), url: shownCover, pluginId: address.isNotEmpty && addressOk ? null : novel.pluginId),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _cover,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: 'Cover image address',
                hintText: 'https://…',
                helperText: "Blank uses the source's cover",
                errorText: addressOk ? null : 'Enter an address starting with http:// or https://',
                suffixIcon: IconButton(tooltip: "Use the source's cover", icon: const Icon(Icons.restart_alt), onPressed: () => setState(_cover.clear)),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
        ]),
        const SizedBox(height: 24),
        Text('Categories', style: text.titleSmall),
        const SizedBox(height: 8),
        if (!novel.inLibrary)
          Text('Add the novel to your library to put it in categories.', style: text.bodySmall)
        else ...[
          if (categories.isEmpty && _pendingNew.isEmpty) Text('No categories yet. In none, a novel is in Default.', style: text.bodySmall),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final c in categories)
              FilterChip(
                label: Text(c.name),
                selected: _selected.contains(c.id),
                onSelected: (on) => setState(() => on ? _selected.add(c.id) : _selected.remove(c.id)),
              ),
            for (final name in _pendingNew)
              InputChip(label: Text(name), selected: true, onDeleted: () => setState(() => _pendingNew.remove(name))),
          ]),
          const SizedBox(height: 8),
          TextField(
            controller: _newCategory,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: 'Add a category',
              hintText: 'Pick one above, or type a name',
              suffixIcon: IconButton(tooltip: 'Add', icon: const Icon(Icons.add), onPressed: () => _addTyped(categories)),
            ),
            onSubmitted: (_) => _addTyped(categories),
          ),
        ],
        const BottomInset(),
      ]),
    );
  }
}
