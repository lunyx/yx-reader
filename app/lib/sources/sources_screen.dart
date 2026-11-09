import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:storage/storage.dart';

import '../core/app_log.dart';
import '../core/services.dart';
import '../core/widgets.dart';
import 'plugin_manager.dart';

final installedPluginsProvider = StreamProvider<List<InstalledPluginRow>>(
    (ref) => ref.watch(servicesProvider).db.sourcesDao.watchInstalledPlugins());

final repositoriesProvider =
    StreamProvider<List<RepositoryRow>>((ref) => ref.watch(servicesProvider).db.sourcesDao.watchRepositories());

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
          ? const Center(child: Text('No sources yet. Install some from the Available tab.'))
          : ListView(children: [
              for (final p in list)
                ListTile(
                  leading: SizedBox.square(dimension: 40, child: Cover(url: p.iconUrl)),
                  title: Text(p.name),
                  subtitle: Text('${p.lang ?? ''} · ${p.version}'),
                  onTap: () => context.push('/source/${Uri.encodeComponent(p.pluginId)}'),
                  trailing: PopupMenuButton<String>(
                    onSelected: (_) => ref.read(servicesProvider).plugins.uninstall(p.pluginId),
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
    final available = ref.watch(availablePluginsProvider);
    final installed = {for (final p in ref.watch(installedPluginsProvider).value ?? <InstalledPluginRow>[]) p.pluginId: p};
    return available.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorRetry(error: e, onRetry: () => ref.invalidate(availablePluginsProvider)),
      data: (all) {
        final q = _query.toLowerCase();
        final list = all.where((p) => q.isEmpty || p.name.toLowerCase().contains(q) || p.lang.toLowerCase().contains(q)).toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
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
                  return ListTile(
                    leading: SizedBox.square(dimension: 40, child: Cover(url: p.iconUrl)),
                    title: Text(p.name),
                    subtitle: Text('${p.lang} · ${p.version}${hasUpdate ? ' (installed ${have.version})' : ''}'),
                    trailing: _busy.contains(p.id)
                        ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2))
                        : have == null
                            ? IconButton(icon: const Icon(Icons.download), tooltip: 'Install', onPressed: () => _install(p))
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
        content: TextField(controller: controller, decoration: const InputDecoration(hintText: 'https://…/plugins.min.json')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, controller.text.trim()), child: const Text('Add')),
        ],
      ),
    );
    if (url != null && url.startsWith('http')) await ref.read(servicesProvider).db.sourcesDao.addRepository(url);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repos = ref.watch(repositoriesProvider).value ?? const <RepositoryRow>[];
    final dao = ref.read(servicesProvider).db.sourcesDao;
    return Scaffold(
      floatingActionButton: FloatingActionButton(onPressed: () => _add(context, ref), child: const Icon(Icons.add)),
      body: ListView(children: [
        for (final r in repos)
          SwitchListTile(
            title: Text(Uri.parse(r.url).host),
            subtitle: Text(r.url, maxLines: 2, overflow: TextOverflow.ellipsis),
            value: r.enabled,
            onChanged: (v) => dao.setRepositoryEnabled(r.url, v),
            secondary: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => dao.removeRepository(r.url)),
          ),
      ]),
    );
  }
}
