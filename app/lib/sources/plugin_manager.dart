import 'dart:convert';

import 'package:plugin_host/plugin_host.dart';
import 'package:plugin_services/plugin_services.dart';
import 'package:storage/storage.dart';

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

  final String id, name, site, lang, version, url;
  final String? iconUrl, customJs, customCss;
  final String repositoryUrl;
}

/// Repositories, installing plugins, and loading them into the plugin host on demand.
class PluginManager {
  PluginManager({required this.db, required this.host, required this.http});

  final AppDatabase db;
  final PluginHost host;
  final PluginHttpClient http;
  final _loading = <String, Future<PluginMetadata>>{};

  static const officialRepository =
      'https://raw.githubusercontent.com/LNReader/lnreader-plugins/plugins/v3.0.0/.dist/plugins.min.json';

  Future<String> _get(String url) async {
    final res = await http.send(BridgeRequest(url: url, method: 'GET', headers: const {}));
    if (res.status != 200) throw StateError('HTTP ${res.status} for $url');
    return utf8.decode(res.body, allowMalformed: true);
  }

  /// All plugins offered by the enabled repositories.
  Future<List<AvailablePlugin>> availablePlugins() async {
    final repos = (await db.sourcesDao.watchRepositories().first).where((r) => r.enabled);
    final lists = await Future.wait(repos.map((r) async {
      try {
        final list = jsonDecode(await _get(r.url)) as List<dynamic>;
        return [for (final p in list) AvailablePlugin.fromJson(p as Map<String, dynamic>, r.url)];
      } catch (_) {
        return <AvailablePlugin>[];
      }
    }));
    return lists.expand((l) => l).toList();
  }

  /// Downloads, validates (by loading it) and saves a plugin.
  Future<PluginMetadata> install(AvailablePlugin p) async {
    final code = await _get(Uri.encodeFull(p.url));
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

  Future<void> uninstall(String pluginId) async {
    _loading.remove(pluginId);
    await host.unload(pluginId);
    await db.sourcesDao.uninstallPlugin(pluginId);
  }

  /// Loads an installed plugin into the host the first time it's needed.
  Future<PluginMetadata> ensureLoaded(String pluginId) {
    final loaded = host.metadata(pluginId);
    if (loaded != null) return Future.value(loaded);
    return _loading[pluginId] ??= () async {
      final row = await db.sourcesDao.installedPluginById(pluginId);
      if (row == null) throw StateError('Plugin $pluginId is not installed');
      return host.load(PluginSource(id: pluginId, code: row.code));
    }()
        .whenComplete(() {
      // Block body: returning the removed future would make it await itself.
      _loading.remove(pluginId);
    });
  }
}
