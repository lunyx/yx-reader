import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:storage/storage.dart';

import '../core/services.dart';
import '../core/widgets.dart';
import '../library/categories.dart';
import '../sources/browse_source_screen.dart' show coverAspectRatio;
import '../book_folders/book_folder_source.dart' show isBookFolder;
import 'sections.dart';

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
  var _groupMode = GroupMode.followDefault;
  var _sectionCount = 0;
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
    final mode = groupModeFromJson((await services.db.settingsDao.novelSettings(widget.novelId))[groupModeKey]);
    final sections = sectionsOf(await services.db.libraryDao.watchChapters(widget.novelId).first).length;
    if (!mounted) return;
    setState(() {
      _novel = novel;
      _title.text = novel?.customName ?? '';
      _cover.text = novel?.customCover ?? '';
      _selected.addAll(categories);
      _groupMode = mode;
      _sectionCount = sections;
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
    await services.db.settingsDao.setNovelSetting(novel.id, groupModeKey, _groupMode == GroupMode.followDefault ? null : _groupMode.name);
    if (novel.inLibrary) {
      final ids = {..._selected};
      for (final name in _pendingNew) {
        ids.add(await cats.ensureCategory(name));
      }
      await cats.setNovelCategories(novel.id, ids);
    }
    if (mounted) Navigator.of(context).pop();
  }

  /// One field: the chosen categories as chips with the typing area after them, and
  /// suggestions below (existing categories not chosen yet, and creating the typed name).
  Widget _categoryField(List<CategoryRow> categories) {
    final typed = _newCategory.text.trim();
    final lower = typed.toLowerCase();
    final chosen = [for (final c in categories) if (_selected.contains(c.id)) c];
    final suggestions = [
      for (final c in categories)
        if (!_selected.contains(c.id) && (lower.isEmpty || c.name.toLowerCase().contains(lower))) c,
    ];
    final exists = categories.any((c) => c.name.trim().toLowerCase() == lower) || _pendingNew.any((n) => n.toLowerCase() == lower);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      InputDecorator(
        decoration: const InputDecoration(labelText: 'Categories', border: OutlineInputBorder()),
        child: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (final c in chosen) InputChip(label: Text(c.name), onDeleted: () => setState(() => _selected.remove(c.id))),
          for (final name in _pendingNew) InputChip(label: Text(name), onDeleted: () => setState(() => _pendingNew.remove(name))),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 140, maxWidth: 260),
            child: IntrinsicWidth(
              child: TextField(
                controller: _newCategory,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration.collapsed(hintText: 'Add a category'),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _addTyped(categories),
              ),
            ),
          ),
        ]),
      ),
      if (suggestions.isNotEmpty || (typed.isNotEmpty && !exists))
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(spacing: 8, runSpacing: 4, children: [
            for (final c in suggestions)
              ActionChip(
                label: Text(c.name),
                onPressed: () => setState(() {
                  _selected.add(c.id);
                  _newCategory.clear();
                }),
              ),
            if (typed.isNotEmpty && !exists)
              ActionChip(avatar: const Icon(Icons.add, size: 18), label: Text('New: $typed'), onPressed: () => _addTyped(categories)),
          ]),
        ),
    ]);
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
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
        ]),
        const SizedBox(height: 24),
        if (!novel.inLibrary)
          InputDecorator(
            decoration: const InputDecoration(labelText: 'Categories', border: OutlineInputBorder(), enabled: false),
            child: Text('Add the novel to your library to put it in categories.', style: text.bodySmall),
          )
        else
          _categoryField(categories),
        // Only online novels that have sections; book folder novels are always grouped.
        if (_sectionCount >= 2 && !isBookFolder(novel.pluginId)) ...[
          const SizedBox(height: 24),
          DropdownButtonFormField<GroupMode>(
            key: const ValueKey('group-by-section'),
            initialValue: _groupMode,
            decoration: const InputDecoration(
              labelText: 'Group by section',
              helperText: 'Show one section at a time, such as a volume or Side Stories',
              border: OutlineInputBorder(),
            ),
            items: [for (final m in GroupMode.values) DropdownMenuItem(value: m, child: Text(m.label))],
            onChanged: (m) => setState(() => _groupMode = m ?? GroupMode.followDefault),
          ),
        ],
        const BottomInset(),
      ]),
    );
  }
}
