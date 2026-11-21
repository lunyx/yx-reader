import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:storage/storage.dart';

import '../core/app_log.dart';
import '../core/login.dart';
import '../core/services.dart';
import '../core/widgets.dart';
import '../local/local_source.dart';
import 'blocked_sources.dart';
import 'hide_source.dart';
import 'plugin_manager.dart';
import 'uninstall_flow.dart';

final installedPluginsProvider = StreamProvider<List<InstalledPluginRow>>(
    (ref) => ref.watch(servicesProvider).db.sourcesDao.watchInstalledPlugins());

final repositoriesProvider =
    StreamProvider<List<RepositoryRow>>((ref) => ref.watch(servicesProvider).db.sourcesDao.watchRepositories());

final localSettingsProvider = StreamProvider<LocalSettings>((ref) => ref.watch(servicesProvider).local.watch());

final availablePluginsProvider = FutureProvider<List<AvailablePlugin>>((ref) {
  ref.watch(repositoriesProvider); // refetch when repositories change
  return ref.watch(servicesProvider).plugins.availablePlugins();
});

/// Installed sources (tap to browse), available plugins and repositories.
class SourcesScreen extends ConsumerWidget {
  const SourcesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Browse'),
            bottom: const TabBar(tabs: [Tab(text: 'Installed'), Tab(text: 'Available'), Tab(text: 'Repositories')]),
          ),
          body: const TabBarView(children: [_Installed(), _Available(), _Repositories()]),
        ),
      );
}

class _Installed extends ConsumerWidget {
  const _Installed();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final installed = ref.watch(installedPluginsProvider);
    return installed.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('$e')),
      data: (list) => list.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('No sources yet. Add a repository, then install sources from the Available tab.', textAlign: TextAlign.center),
              ),
            )
          : ListView(children: [
              for (final p in list)
                ListTile(
                  leading: SizedBox.square(dimension: 40, child: Cover(url: p.iconUrl)),
                  title: Text(p.name),
                  // Local shows its folder; it is turned off in the Repositories tab, not uninstalled.
                  subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.pluginId == localPluginId ? (p.site ?? '') : '${p.lang ?? ''} · ${p.version}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    if (p.pluginId != localPluginId) SourceLoginLine(pluginId: p.pluginId),
                  ]),
                  onTap: () => context.push('/source/${Uri.encodeComponent(p.pluginId)}'),
                  trailing: p.pluginId == localPluginId ? null : PopupMenuButton<String>(
                    onSelected: (_) async {
                      final services = ref.read(servicesProvider);
                      if (await confirmUninstall(context, services, p.pluginId, p.name)) await services.plugins.uninstall(p.pluginId);
                    },
                    itemBuilder: (_) => const [PopupMenuItem(value: 'uninstall', child: Text('Uninstall'))],
                  ),
                ),
            ]),
    );
  }
}

class _Available extends ConsumerStatefulWidget {
  const _Available();
  @override
  ConsumerState<_Available> createState() => _AvailableState();
}

class _AvailableState extends ConsumerState<_Available> {
  var _query = '';
  final _busy = <String>{};

  Future<void> _install(AvailablePlugin p) async {
    setState(() => _busy.add(p.id));
    try {
      await ref.read(servicesProvider).plugins.install(p);
      ref.read(servicesProvider).log.info(LogSource.plugin, 'Installed ${p.id} ${p.version}');
    } catch (e, st) {
      ref.read(servicesProvider).log.error(LogSource.plugin, 'Installing ${p.id} failed', error: e, stack: st);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Install failed: ${describeError(e)}')));
      }
    } finally {
      if (mounted) setState(() => _busy.remove(p.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final repos = ref.watch(repositoriesProvider).value;
    if (repos != null && repos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Add a plugin repository to see available sources.', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => DefaultTabController.of(context).animateTo(2), child: const Text('Repositories')),
          ]),
        ),
      );
    }
    final available = ref.watch(availablePluginsProvider);
    final installed = {for (final p in ref.watch(installedPluginsProvider).value ?? <InstalledPluginRow>[]) p.pluginId: p};
    return available.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorRetry(error: e, onRetry: () => ref.invalidate(availablePluginsProvider)),
      data: (all) {
        final q = _query.toLowerCase();
        final blocked = ref.watch(blockedSourcesProvider).value ?? <String>{};
        final list = orderAvailable(
            all.where((p) => q.isEmpty || p.name.toLowerCase().contains(q) || p.lang.toLowerCase().contains(q)).toList(), blocked);
        return Column(children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search plugins', border: OutlineInputBorder(), isDense: true),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.refresh(availablePluginsProvider.future),
              child: ListView.builder(
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final p = list[i];
                  final have = installed[p.id];
                  final hasUpdate = have != null && have.version != p.version;
                  if (blocked.contains(p.id)) {
                    // Hidden by the user: grayed, last, and out of the search of uninstalled sources.
                    return Opacity(
                      opacity: 0.5,
                      child: ListTile(
                        leading: SizedBox.square(dimension: 40, child: Cover(url: p.iconUrl)),
                        title: Text(p.name),
                        subtitle: Text('${p.lang} · ${p.version} · hidden'),
                        trailing: TextButton(onPressed: () => setSourceBlocked(ref, p.id, false), child: const Text('Restore')),
                      ),
                    );
                  }
                  return ListTile(
                    leading: SizedBox.square(dimension: 40, child: Cover(url: p.iconUrl)),
                    title: Text(p.name),
                    subtitle: Text('${p.lang} · ${p.version}${hasUpdate ? ' (installed ${have.version})' : ''}'),
                    onLongPress: have == null ? () => confirmHideSource(context, ref, p.id, p.name) : null,
                    trailing: _busy.contains(p.id)
                        ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2))
                        : have == null
                            ? Row(mainAxisSize: MainAxisSize.min, children: [
                                IconButton(
                                    icon: const Icon(Icons.visibility_off_outlined),
                                    tooltip: 'Hide this source',
                                    onPressed: () => confirmHideSource(context, ref, p.id, p.name)),
                                IconButton(icon: const Icon(Icons.download), tooltip: 'Install', onPressed: () => _install(p)),
                              ])
                            : hasUpdate
                                ? IconButton(icon: const Icon(Icons.update), tooltip: 'Update', onPressed: () => _install(p))
                                : const Icon(Icons.check),
                  );
                },
              ),
            ),
          ),
        ]);
      },
    );
  }
}

class _Repositories extends ConsumerWidget {
  const _Repositories();

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final url = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Add repository'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(hintText: 'https://…/plugins.min.json'),
          ),
          const SizedBox(height: 12),
          Text('Plugins run code from this repository. Only add repositories you trust.', style: Theme.of(c).textTheme.bodySmall),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, controller.text.trim()), child: const Text('Add')),
        ],
      ),
    );
    if (url == null || url.isEmpty || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    if (!url.startsWith('https://') && !url.startsWith('http://')) {
      messenger.showSnackBar(const SnackBar(content: Text('Enter the repository address, starting with https://')));
      return;
    }
    try {
      final count = await ref.read(servicesProvider).plugins.addRepository(url);
      messenger.showSnackBar(SnackBar(content: Text('Added: $count plugin${count == 1 ? '' : 's'} available')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e is FormatException ? e.message : 'Could not add: ${describeError(e)}')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repos = ref.watch(repositoriesProvider).value ?? const <RepositoryRow>[];
    final services = ref.read(servicesProvider);
    final dao = services.db.sourcesDao;
    final local = ref.watch(localSettingsProvider).value ?? const LocalSettings();
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _add(context, ref), icon: const Icon(Icons.add), label: const Text('Add repository')),
      body: ListView(children: [
        // Local is not a real repository: a built-in row that behaves like one.
        // Turning it on asks for the folder; deleting forgets the folder.
        SwitchListTile(
          key: const ValueKey('local-record'),
          title: const Text('Local'),
          isThreeLine: true,
          subtitle: Text(local.display ?? 'Novels from a folder of EPUB files on this device. Turn on to choose the folder.'),
          value: local.enabled,
          onChanged: (on) async {
            if (on) {
              if (!await services.local.enable() && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Local stays off until you choose a folder')));
              }
            } else {
              await services.local.disable();
            }
          },
          secondary: IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Forget the folder',
            onPressed: local.folderId == null ? null : () => services.local.clear(),
          ),
        ),
        if (repos.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'No repositories yet.\n\n'
              'Sources come from plugin repositories: a link to a plugins.min.json file. The app includes none; '
              'add the ones you want, and their plugins appear under Available. LNReader plugin repositories work here.',
            ),
          ),
        for (final r in repos)
          SwitchListTile(
            title: Text(repositoryLabel(r.url)),
            isThreeLine: true,
            subtitle: Text(r.url),
            value: r.enabled,
            onChanged: (v) => dao.setRepositoryEnabled(r.url, v),
            secondary: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => dao.removeRepository(r.url)),
          ),
      ]),
    );
  }
}

/// A short name for a repository link: `owner/repo` for GitHub-hosted ones
/// (raw.githubusercontent.com/owner/repo/...), otherwise the host. All
/// GitHub repositories share one host, so the host alone can't tell them apart.
String repositoryLabel(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.host.isEmpty) return url;
  final parts = uri.pathSegments;
  if ((uri.host == 'raw.githubusercontent.com' || uri.host == 'github.com') && parts.length >= 2) {
    return '${parts[0]}/${parts[1]}';
  }
  return uri.host;
}
