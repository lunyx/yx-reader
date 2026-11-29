import 'dart:convert';

import 'package:plugin_host/plugin_host.dart';
import 'package:plugin_services/plugin_services.dart';
import 'package:storage/storage.dart';

import '../book_folders/book_folder_source.dart';

/// A plugin listed in a repository's plugins.min.json.
class AvailablePlugin {
  AvailablePlugin.fromJson(Map<String, dynamic> j, this.repositoryUrl)
      : id = j['id'] as String,
        name = j['name'] as String,
        site = j['site'] as String? ?? '',
        lang = j['lang'] as String? ?? '',
        version = j['version'] as String,
        url = j['url'] as String,
        iconUrl = j['iconUrl'] as String?,
        customJs = j['customJS'] as String?,
        customCss = j['customCSS'] as String?;

  /// Null for an entry missing required fields.
  static AvailablePlugin? tryParse(Object? j, String repositoryUrl) {
    if (j is! Map<String, dynamic>) return null;
    try {
      return AvailablePlugin.fromJson(j, repositoryUrl);
    } on TypeError {
      return null;
    }
  }

  final String id, name, site, lang, version, url;
  final String? iconUrl, customJs, customCss;
  final String repositoryUrl;
}

/// A novel's source isn't installed (uninstalled, or gone from its repository).
/// Not a failure of the source, so it isn't retried or counted as one.
class SourceNotInstalled implements Exception {
  const SourceNotInstalled(this.pluginId);
  final String pluginId;
  @override
  String toString() => 'Source $pluginId is not installed';
}

/// The plugin's script couldn't be downloaded from its repository (e.g.
/// raw.githubusercontent.com). The source's own site was never contacted.
class PluginDownloadError implements Exception {
  const PluginDownloadError(this.pluginName, this.host, this.detail);
  final String pluginName, host, detail;
  @override
  String toString() => 'Could not download $pluginName from $host: $detail';
}

/// Repositories, installing plugins, and loading them into the plugin host on demand.
class PluginManager {
  PluginManager({required this.db, required this.host, required this.http});

  final AppDatabase db;
  final PluginHost host;
  final PluginHttpClient http;
  final _loading = <String, Future<PluginMetadata>>{};
  final _codeCache = <String, String>{}; // 'id|version' -> downloaded code (this session)

  Future<String> _get(String url) async {
    final res = await http.send(BridgeRequest(url: url, method: 'GET', headers: const {}));
    if (res.status != 200) throw StateError('HTTP ${res.status} for $url');
    return utf8.decode(res.body, allowMalformed: true);
  }

  /// Adds a repository after checking that [url] serves a plugin list (the
  /// app ships none; users add their own). Returns how many plugins it lists.
  Future<int> addRepository(String url) async {
    final Object? json;
    try {
      json = jsonDecode(await _get(url));
    } on FormatException {
      throw const FormatException('Not a plugin repository: the address does not return a plugin list (plugins.min.json)');
    }
    if (json is! List) throw const FormatException('Not a plugin repository: expected a list of plugins');
    final plugins = json.map((p) => AvailablePlugin.tryParse(p, url)).whereType<AvailablePlugin>().toList();
    if (plugins.isEmpty && json.isNotEmpty) throw const FormatException('Not a plugin repository: no plugins could be read from it');
    await db.sourcesDao.addRepository(url);
    return plugins.length;
  }

  /// All plugins offered by the enabled repositories.
  Future<List<AvailablePlugin>> availablePlugins() async {
    final repos = (await db.sourcesDao.watchRepositories().first).where((r) => r.enabled);
    final lists = await Future.wait(repos.map((r) async {
      try {
        final list = jsonDecode(await _get(r.url)) as List<dynamic>;
        // A malformed entry is skipped, not the whole repository.
        return list.map((p) => AvailablePlugin.tryParse(p, r.url)).whereType<AvailablePlugin>().toList();
      } catch (_) {
        return <AvailablePlugin>[];
      }
    }));
    return lists.expand((l) => l).toList();
  }

  /// Downloads, validates (by loading it) and saves a plugin.
  Future<PluginMetadata> install(AvailablePlugin p) async {
    final code = await _code(p);
    final meta = await host.load(PluginSource(id: p.id, code: code));
    await db.sourcesDao.savePlugin(
      pluginId: p.id,
      name: meta.name,
      version: meta.version,
      code: code,
      repositoryUrl: p.repositoryUrl,
      lang: p.lang,
      site: meta.site,
      iconUrl: p.iconUrl,
      customJs: p.customJs,
      customCss: p.customCss,
    );
    _loading[p.id] = Future.value(meta);
    return meta;
  }

  /// The plugin's script: this session's copy, else downloaded from its repository.
  Future<String> _code(AvailablePlugin p) async {
    final key = '${p.id}|${p.version}';
    final cached = _codeCache[key];
    if (cached != null) return cached;
    try {
      return _codeCache[key] = await _get(Uri.encodeFull(p.url));
    } catch (e) {
      throw PluginDownloadError(p.name, Uri.tryParse(p.url)?.host ?? p.url, '$e');
    }
  }

  /// Downloads and loads a plugin without installing it, to search or look at
  /// a novel before deciding. Nothing is saved; call [releaseIfNotInstalled] when done.
  Future<PluginMetadata> loadWithoutInstalling(AvailablePlugin p) async {
    final loaded = host.metadata(p.id);
    if (loaded != null) return loaded;
    final code = await _code(p);
    return host.load(PluginSource(id: p.id, code: code));
  }

  /// Unloads a plugin that was only loaded for a look (installed ones stay).
  Future<void> releaseIfNotInstalled(String pluginId) async {
    if (await db.sourcesDao.installedPluginById(pluginId) != null) return;
    await host.unload(pluginId);
  }

  Future<void> uninstall(String pluginId) async {
    _loading.remove(pluginId);
    await host.unload(pluginId);
    await db.sourcesDao.uninstallPlugin(pluginId);
  }

  /// Loads an installed plugin into the host the first time it's needed.
  Future<PluginMetadata> ensureLoaded(String pluginId) {
    // A book folder: built in, no code to load; named after the folder.
    if (isBookFolder(pluginId)) return db.sourcesDao.bookFolderById(pluginId).then((f) => BookFolderSource.metadataFor(pluginId, f?.name ?? 'Book folder'));
    final loaded = host.metadata(pluginId);
    if (loaded != null) return Future.value(loaded);
    return _loading[pluginId] ??= () async {
      final row = await db.sourcesDao.installedPluginById(pluginId);
      if (row == null) throw SourceNotInstalled(pluginId);
      return host.load(PluginSource(id: pluginId, code: row.code));
    }()
        .whenComplete(() {
      // Block body: returning the removed future would make it await itself.
      _loading.remove(pluginId);
    });
  }
}
