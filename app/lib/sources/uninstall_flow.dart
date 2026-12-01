import 'package:material_ui/material_ui.dart';

import '../core/app_log.dart';
import '../core/services.dart';
import '../book_folders/book_folder_source.dart' show isBookFolder;

/// Asks before uninstalling a source, naming the library novels that come
/// from it. Returns whether to go ahead.
Future<bool> confirmUninstall(BuildContext context, AppServices services, String pluginId, String name) async {
  final novels = await services.db.libraryDao.libraryNovelsOf(pluginId);
  if (!context.mounted) return false;
  const shown = 8;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('Uninstall $name?'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (novels.isEmpty)
            const Text('No novels in your library come from this source.')
          else ...[
            Text('${novels.length} novel${novels.length == 1 ? '' : 's'} in your library ${novels.length == 1 ? 'comes' : 'come'} from this source:'),
            const SizedBox(height: 8),
            for (final n in novels.take(shown)) Text('• ${n.customName ?? n.name}', maxLines: 1, overflow: TextOverflow.ellipsis),
            if (novels.length > shown) Text('…and ${novels.length - shown} more'),
            const SizedBox(height: 12),
            const Text(
              'They stay in your library with their reading progress and downloaded chapters. '
              'Without the source, new chapters can\'t be checked and chapters you haven\'t downloaded can\'t be opened, '
              'until you install it again.',
            ),
          ],
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Uninstall')),
      ],
    ),
  );
  return ok == true;
}

/// After a novel leaves the library: if it was the last one from its source,
/// offers to uninstall the source too.
Future<void> offerUninstallIfUnused(BuildContext context, AppServices services, String pluginId) async {
  if (isBookFolder(pluginId)) return; // turned off in Browse > Repositories, not uninstalled
  final installed = await services.db.sourcesDao.installedPluginById(pluginId);
  if (installed == null || (await services.db.libraryDao.libraryNovelsOf(pluginId)).isNotEmpty) return;
  if (!context.mounted) return;
  final yes = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('Uninstall ${installed.name}?'),
      content: Text('That was the last novel in your library from ${installed.name}. Uninstall the source too?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Uninstall')),
      ],
    ),
  );
  if (yes != true) return;
  await services.plugins.uninstall(pluginId);
  services.log.info(LogSource.plugin, 'Uninstalled $pluginId after its last library novel was removed');
}
