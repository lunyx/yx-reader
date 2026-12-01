import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:storage/storage.dart';

import '../core/app_log.dart';
import '../core/services.dart';
import '../core/widgets.dart';
import '../router.dart';
import '../sources/blocked_sources.dart';
import '../sources/hide_source.dart';
import '../sources/plugin_manager.dart';
import '../sources/sources_screen.dart' show availablePluginsProvider, installedPluginsProvider;
import '../sources/source_preview_screen.dart';
import '../sources/browse_source_screen.dart' show NovelTile;
import 'library_screen.dart';
import 'uninstalled_search.dart';

enum SourceSearchState { loading, done, failed }

/// One source's part of a search.
class SourceResults {
  SourceResults(this.plugin);
  final InstalledPluginRow plugin;
  var state = SourceSearchState.loading;
  List<NovelItem> novels = const [];
  Object? error;
}

typedef SourceSearcher = Future<List<NovelItem>> Function(String pluginId, String term);

/// Searches every installed source at once. Each source is its own action:
/// its search runs on its own, results show as they arrive, and a source
/// that fails or is slow doesn't hold up the others.
class GlobalSearch extends ChangeNotifier {
  GlobalSearch({required SourceSearcher search, this.onError}) : _search = search;

  /// Called with every source failure (for the app log).
  final void Function(InstalledPluginRow plugin, String term, Object error, StackTrace stack)? onError;

  final SourceSearcher _search;
  var query = '';
  List<SourceResults> sources = const [];
  var _generation = 0;
  var _disposed = false;

  bool get searching => sources.any((s) => s.state == SourceSearchState.loading);

  /// Starts a search (replacing any running one); completes when every source answered.
  Future<void> run(String term, List<InstalledPluginRow> plugins) async {
    final generation = ++_generation;
    query = term.trim();
    sources = [for (final p in plugins) SourceResults(p)];
    notifyListeners();
    if (query.isEmpty) return;
    await Future.wait([for (final s in sources) _one(generation, s, query)]);
  }

  /// Searches one source again (after a failure).
  Future<void> retry(SourceResults s) {
    s
      ..state = SourceSearchState.loading
      ..error = null;
    notifyListeners();
    return _one(_generation, s, query);
  }

  Future<void> _one(int generation, SourceResults s, String term) async {
    try {
      final found = await _search(s.plugin.pluginId, term);
      if (generation != _generation || _disposed) return;
      s
        ..novels = found
        ..state = SourceSearchState.done;
    } catch (e, st) {
      onError?.call(s.plugin, term, e, st);
      if (generation != _generation || _disposed) return;
      s
        ..error = e
        ..state = SourceSearchState.failed;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Search all installed sources for new novels; tap a result to open it (and add it to the library there).
class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({super.key, required this.query});
  final String query;

  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends ConsumerState<GlobalSearchScreen> {
  late final _field = TextEditingController(text: widget.query);
  late final GlobalSearch _search;
  late final UninstalledSearch _uninstalled;
  late final PluginManager _plugins = ref.read(servicesProvider).plugins;
  var _noSources = false;
  String? _lang; // language for the search of sources that aren't installed

  @override
  void initState() {
    super.initState();
    final services = ref.read(servicesProvider);
    _search = GlobalSearch(
      search: (id, term) async {
        await services.plugins.ensureLoaded(id);
        return services.sources.searchNovels(id, term, 1);
      },
      onError: (plugin, term, e, st) =>
          services.log.error(LogSource.plugin, '${plugin.pluginId}: search "$term" failed', error: e, stack: st),
    );
    _plugins; // resolved now: the provider can't be read once the screen is gone
    _uninstalled = UninstalledSearch(
      search: (plugin, term) async {
        try {
          await services.plugins.loadWithoutInstalling(plugin);
          final found = await services.sources.searchNovels(plugin.id, term, 1);
          // Keep the source loaded only while it has something to show (a tap opens it).
          if (found.isEmpty) await services.plugins.releaseIfNotInstalled(plugin.id);
          return found;
        } catch (_) {
          await services.plugins.releaseIfNotInstalled(plugin.id);
          rethrow;
        }
      },
      onError: (p, term, e, st) =>
          services.log.error(LogSource.plugin, '${p.id}: search "$term" (not installed) failed', error: e, stack: st),
    );
    _start(widget.query);
  }

  Future<void> _start(String term) async {
    // A new term: the earlier search of sources that aren't installed no longer applies.
    _uninstalled.cancel();
    _uninstalled.run('', const []);
    final plugins = await ref.read(servicesProvider).db.sourcesDao.watchInstalledPlugins().first;
    if (!mounted) return;
    setState(() => _noSources = plugins.isEmpty);
    await _search.run(term, plugins);
  }

  @override
  void dispose() {
    final loaded = _uninstalled.withResults.map((r) => r.plugin.id).toList();
    _uninstalled.dispose();
    // Unload the sources that were kept loaded for their results.
    if (loaded.isNotEmpty) {
      final plugins = _plugins;
      for (final id in loaded) {
        plugins.releaseIfNotInstalled(id);
      }
    }
    _search.dispose();
    _field.dispose();
    super.dispose();
  }

  Future<void> _openSite(SourceResults r) async {
    final services = ref.read(servicesProvider);
    final site = (await services.plugins.ensureLoaded(r.plugin.pluginId)).site;
    if (mounted) context.push(webViewLocation(site, pluginId: r.plugin.pluginId));
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(libraryProvider).value ?? const <LibraryNovel>[];
    final inLibrary = {for (final l in library) '${l.novel.pluginId}|${l.novel.path}'};
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _field,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(hintText: 'Search all sources', border: InputBorder.none),
          onSubmitted: (q) => _start(q),
        ),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([_search, _uninstalled]),
        builder: (context, _) => _results(context, inLibrary),
      ),
    );
  }

  Widget _uninstalledPanel(BuildContext context) {
    final u = _uninstalled;
    final text = Theme.of(context).textTheme;
    final available = ref.watch(availablePluginsProvider);
    final blocked = ref.watch(blockedSourcesProvider).value ?? <String>{};
    final hidden = blocked; // sources hidden while results are showing disappear from them
    final installedList = ref.watch(installedPluginsProvider).value; // null until known: then nothing is searched
    final installedIds = {for (final p in installedList ?? <InstalledPluginRow>[]) p.pluginId};
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text("Can't find it?", style: text.titleSmall),
        const SizedBox(height: 4),
        Text('Search sources you haven\'t installed. Nothing is installed until you add a novel.', style: text.bodySmall),
        const SizedBox(height: 8),
        available.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text('Could not load the source lists: ${describeError(e)}', style: text.bodySmall),
          data: (all) {
            final langs = languagesOf(all);
            if (langs.isEmpty) return Text('Add a plugin repository under Browse to search more sources.', style: text.bodySmall);
            final lang = _lang ?? (langs.contains('English') ? 'English' : langs.first);
            final targets = installedList == null ? <AvailablePlugin>[] : searchableUninstalled(all, lang: lang, installedIds: installedIds, blocked: blocked);
            return Row(children: [
              DropdownButton<String>(
                value: lang,
                onChanged: u.running ? null : (v) => setState(() => _lang = v),
                items: [for (final l in langs) DropdownMenuItem(value: l, child: Text(l))],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: u.running
                    ? OutlinedButton(onPressed: u.cancel, child: const Text('Stop'))
                    : FilledButton.icon(
                        icon: const Icon(Icons.travel_explore),
                        label: Text('Search ${targets.length} sources'),
                        onPressed: targets.isEmpty ? null : () => u.run(_search.query, targets),
                      ),
              ),
            ]);
          },
        ),
        if (u.sources.isNotEmpty) ...[
          const SizedBox(height: 8),
          if (u.running) const LinearProgressIndicator(),
          Text(
            '${u.running ? 'Searching' : 'Searched'} ${u.finished} of ${u.total} sources · ${u.withResults.length} with results'
            '${u.failedCount > 0 ? ' · ${u.failedCount} failed' : ''}${u.skippedCount > 0 ? ' · ${u.skippedCount} skipped' : ''}',
            style: text.bodySmall,
          ),
        ],
        for (final r in u.withResults.where((r) => !hidden.contains(r.plugin.id)))
          _SourceSection(
            title: '${r.plugin.name} (not installed)',
            iconUrl: r.plugin.iconUrl,
            novels: r.novels,
            inLibrary: const {},
            onHide: () => confirmHideSource(context, ref, r.plugin.id, r.plugin.name),
            onOpen: (n) => context.push(previewLocation,
                extra: SourcePreviewArgs(plugin: r.plugin, path: n.path, name: n.name, cover: n.cover)),
          ),
        // Failed sources, with the error: check the site in the browser, retry, or hide a source that is out of date.
        for (final r in u.failed.where((r) => !hidden.contains(r.plugin.id)))
          FailedSourceTile(
            name: '${r.plugin.name} (not installed)',
            error: r.error!,
            onOpenSite: () => context.push(webViewLocation(r.plugin.site, pluginId: r.plugin.id)),
            onRetry: () => u.retry(r),
            hint: ref.read(servicesProvider).blockedNotes.hintFor(r.plugin.id),
            onHide: () => confirmHideSource(context, ref, r.plugin.id, r.plugin.name),
          ),
      ]),
    );
  }

  Widget _results(BuildContext context, Set<String> inLibrary) {
    final s = _search;
    final withResults = [for (final r in s.sources) if (r.state == SourceSearchState.done && r.novels.isNotEmpty) r];
    final loading = [for (final r in s.sources) if (r.state == SourceSearchState.loading) r];
    final failed = [for (final r in s.sources) if (r.state == SourceSearchState.failed) r];
    final empty = [for (final r in s.sources) if (r.state == SourceSearchState.done && r.novels.isEmpty) r];
    final text = Theme.of(context).textTheme;
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      if (_noSources)
        Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('No sources installed.\n\nAdd a plugin repository and install sources under Browse.', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => context.go('/browse'), child: const Text('Browse')),
          ]),
        ),
      if (s.query.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(
            s.searching ? 'Searching ${loading.length} of ${s.sources.length} sources…' : '${withResults.length} of ${s.sources.length} sources have results',
            style: text.bodySmall,
          ),
        ),
      if (s.searching) const LinearProgressIndicator(),
      for (final r in withResults)
        _SourceSection(
          title: r.plugin.name,
          iconUrl: r.plugin.iconUrl,
          novels: r.novels,
          inLibrary: inLibrary,
          pluginId: r.plugin.pluginId,
          onOpen: (n) => context.push(novelLocation(r.plugin.pluginId, n.path)),
        ),
      for (final r in loading)
        ListTile(
          dense: true,
          leading: const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
          title: Text(r.plugin.name),
        ),
      for (final r in failed)
        FailedSourceTile(
          name: r.plugin.name,
          error: r.error!,
          onOpenSite: () => _openSite(r),
          onRetry: () => _search.retry(r),
          hint: ref.read(servicesProvider).blockedNotes.hintFor(r.plugin.pluginId),
        ),
      if (empty.isNotEmpty && !s.searching)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Text('No results in: ${empty.map((e) => e.plugin.name).join(', ')}', style: text.bodySmall),
        ),
      if (s.query.isNotEmpty && !s.searching) _uninstalledPanel(context),
      const BottomInset(),
    ]);
  }
}

/// A source whose search failed: the error, the site in the browser (to tell
/// an app problem from a site problem), Retry, and, for sources that aren't
/// installed, Hide. The text takes the full width and the actions sit below it,
/// so it stays readable on a small screen.
class FailedSourceTile extends StatelessWidget {
  const FailedSourceTile({super.key, required this.name, required this.error, required this.onOpenSite, required this.onRetry, this.onHide, this.hint});
  final String name;
  final Object error;

  /// Why it failed, when the error alone doesn't say.
  final String? hint;
  final VoidCallback onOpenSite, onRetry;
  final VoidCallback? onHide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onOpenSite,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 2), child: Icon(Icons.error_outline, size: 20, color: theme.colorScheme.error)),
            const SizedBox(width: 12),
            Expanded(child: Text(name, style: theme.textTheme.titleSmall)),
          ]),
          Padding(
            padding: const EdgeInsets.only(left: 32, top: 2),
            child: Text(describeError(error), style: theme.textTheme.bodySmall),
          ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(left: 32, top: 2),
              child: Text(hint!, style: theme.textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic)),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(spacing: 4, children: [
              TextButton.icon(onPressed: onOpenSite, icon: const Icon(Icons.public, size: 18), label: const Text('Open in browser')),
              TextButton(onPressed: onRetry, child: const Text('Retry')),
              if (onHide != null) TextButton(onPressed: onHide, child: const Text('Hide')),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _SourceSection extends StatelessWidget {
  const _SourceSection({
    required this.title,
    required this.iconUrl,
    required this.novels,
    required this.inLibrary,
    required this.onOpen,
    this.pluginId,
    this.onHide,
  });
  final String title;
  final String? iconUrl;
  final List<NovelItem> novels;
  final Set<String> inLibrary;
  final String? pluginId;
  final void Function(NovelItem novel) onOpen;

  /// Offers hiding the source (sources that aren't installed).
  final VoidCallback? onHide;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Row(children: [
          SizedBox.square(dimension: 24, child: Cover(url: iconUrl)),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleSmall, overflow: TextOverflow.ellipsis)),
          Text('${novels.length} result${novels.length == 1 ? '' : 's'}', style: Theme.of(context).textTheme.bodySmall),
          if (onHide != null) IconButton(tooltip: 'Hide this source', icon: const Icon(Icons.visibility_off_outlined, size: 20), onPressed: onHide),
        ]),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (i, n) in novels.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            SizedBox(
              width: 104,
              child: NovelTile(
                title: n.name,
                badge: pluginId != null && inLibrary.contains('$pluginId|${n.path}') ? 'In library' : null,
                cover: Cover(url: n.cover, pluginId: pluginId),
                onTap: () => onOpen(n),
              ),
            ),
          ],
        ]),
      ),
    ]);
  }
}
