import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'blocked_sources.dart';

/// Asks, naming the source, then hides it (out of the way in Available and
/// skipped when searching sources that aren't installed).
Future<void> confirmHideSource(BuildContext context, WidgetRef ref, String pluginId, String name) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('Hide $name?'),
      content: const Text("It won't be searched, and moves to the bottom of the Available list, where you can restore it."),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Hide')),
      ],
    ),
  );
  if (ok == true) await setSourceBlocked(ref, pluginId, true);
}
