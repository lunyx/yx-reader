import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'pronunciations.dart';

/// Edits the TTS pronunciations: the global list ([novelId] null) or one novel's.
class PronunciationsScreen extends ConsumerWidget {
  const PronunciationsScreen({super.key, this.novelId, this.novelName});
  final String? novelId;
  final String? novelName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = novelId;
    final async = id == null ? ref.watch(globalPronunciationsProvider) : ref.watch(novelPronunciationsProvider(id));
    final entries = async.value ?? const <Pronunciation>[];
    Future<void> save(List<Pronunciation> list) => savePronunciations(ref, list, novelId: id);

    Future<void> edit([int? index]) async {
      final result = await showDialog<Pronunciation>(context: context, builder: (_) => _EntryDialog(initial: index == null ? null : entries[index]));
      if (result == null) return;
      final list = [...entries];
      // One entry per spelling: editing or adding a spelling that exists replaces it.
      list.removeWhere((e) => e.written.toLowerCase() == result.written.toLowerCase());
      if (index != null && index < entries.length) list.remove(entries[index]);
      list.add(result);
      list.sort((a, b) => a.written.toLowerCase().compareTo(b.written.toLowerCase()));
      await save(list);
    }

    return Scaffold(
      appBar: AppBar(title: Text(id == null ? 'Pronunciations: all novels' : 'Pronunciations: ${novelName ?? 'this novel'}')),
      floatingActionButton: FloatingActionButton(key: const ValueKey('pronunciation-add'), tooltip: 'Add', onPressed: edit, child: const Icon(Icons.add)),
      body: entries.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  id == null
                      ? 'Words TTS should say differently in every novel, such as "qi" or "dantian". A novel\'s own list overrides these.'
                      : 'Names and words TTS should say differently in this novel, such as "Li Qi Ye" said as "Lee Chee Yeh".',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(children: [
              for (var i = 0; i < entries.length; i++)
                ListTile(
                  title: Text(entries[i].written),
                  subtitle: Text('Said as: ${entries[i].sayAs}'),
                  onTap: () => edit(i),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Delete',
                    onPressed: () => save([...entries]..removeAt(i)),
                  ),
                ),
              const SizedBox(height: 80), // room above the add button
            ]),
    );
  }
}

class _EntryDialog extends StatefulWidget {
  const _EntryDialog({this.initial});
  final Pronunciation? initial;
  @override
  State<_EntryDialog> createState() => _EntryDialogState();
}

class _EntryDialogState extends State<_EntryDialog> {
  late final _written = TextEditingController(text: widget.initial?.written);
  late final _sayAs = TextEditingController(text: widget.initial?.sayAs);

  @override
  void dispose() {
    _written.dispose();
    _sayAs.dispose();
    super.dispose();
  }

  bool get _valid => _written.text.trim().isNotEmpty && _sayAs.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.initial == null ? 'Add pronunciation' : 'Edit pronunciation'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            key: const ValueKey('pronunciation-written'),
            controller: _written,
            autofocus: widget.initial == null,
            decoration: const InputDecoration(labelText: 'Written', hintText: 'Li Qi Ye'),
            onChanged: (_) => setState(() {}),
          ),
          TextField(
            key: const ValueKey('pronunciation-say-as'),
            controller: _sayAs,
            decoration: const InputDecoration(labelText: 'Say as', hintText: 'Lee Chee Yeh'),
            onChanged: (_) => setState(() {}),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: _valid ? () => Navigator.pop(context, (written: _written.text.trim(), sayAs: _sayAs.text.trim())) : null,
            child: const Text('Save'),
          ),
        ],
      );
}
