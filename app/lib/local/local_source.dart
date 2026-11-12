import 'package:plugin_host/plugin_host.dart';
import 'package:storage/storage.dart';

import 'folder_access.dart';

/// The built-in Local source's id; no plugin may use it.
const localPluginId = 'local';

/// Settings key for [LocalSettings].
const localSettingsKey = 'localSource';

/// The Local source's stored state: whether it is on, and the folder it reads.
/// Turning it off keeps the folder; deleting the record clears both.
class LocalSettings {
  const LocalSettings({this.enabled = false, this.folderId, this.display});
  final bool enabled;

  /// What [FolderAccess] needs to reach the folder (a path or a document URI).
  final String? folderId;

  /// The folder's location, for the user.
  final String? display;

  Map<String, Object?> toJson() => {'enabled': enabled, 'folderId': folderId, 'display': display};

  static LocalSettings fromJson(Object? json) {
    if (json is! Map) return const LocalSettings();
    return LocalSettings(
      enabled: json['enabled'] == true,
      folderId: json['folderId'] is String ? json['folderId'] as String : null,
      display: json['display'] is String ? json['display'] as String : null,
    );
  }
}

/// The folder is not set, or it can't be opened (removed, access revoked).
class LocalFolderUnavailable implements Exception {
  const LocalFolderUnavailable(this.reason);
  final String reason;
  @override
  String toString() => reason;
}

/// Natural order: "Vol 2" before "Vol 10", ignoring case.
int compareNatural(String a, String b) {
  final x = RegExp(r'\d+|\D+').allMatches(a.toLowerCase()).map((m) => m[0]!).toList();
  final y = RegExp(r'\d+|\D+').allMatches(b.toLowerCase()).map((m) => m[0]!).toList();
  for (var i = 0; i < x.length && i < y.length; i++) {
    final p = x[i], q = y[i];
    final numeric = int.tryParse(p) != null && int.tryParse(q) != null;
    final c = numeric ? BigInt.parse(p).compareTo(BigInt.parse(q)) : p.compareTo(q);
    if (c != 0) return c;
  }
  return x.length - y.length;
}

/// Novels from a folder of EPUBs: one subfolder per novel. Browsing and
/// searching work now; reading the EPUBs inside comes with the EPUB step.
class LocalSource implements SourceCalls {
  LocalSource({required this.access, required this.settings});

  final FolderAccess access;
  final Future<LocalSettings> Function() settings;

  /// What the app needs to know about the source, like a plugin's metadata.
  static const metadata = PluginMetadata(
    id: localPluginId,
    name: 'Local',
    site: '',
    version: '1',
    methods: {'popularNovels', 'searchNovels', 'parseNovel', 'parseChapter'},
  );

  /// The novels: the root's subfolders, in natural order.
  Future<List<NovelItem>> _novels() async {
    final s = await settings();
    final folder = s.folderId;
    if (!s.enabled || folder == null) throw const LocalFolderUnavailable('The Local folder is not set.');
    if (!await access.canOpen(folder)) {
      throw LocalFolderUnavailable('The Local folder can\'t be opened: ${s.display ?? folder}. It may have been removed, or access was revoked.');
    }
    final dirs = [for (final e in await access.list(folder)) if (e.isDir) e]..sort((a, b) => compareNatural(a.name, b.name));
    return [for (final d in dirs) NovelItem(name: d.name, path: d.name)];
  }

  @override
  Future<List<NovelItem>> popularNovels(String pluginId, int page, {bool showLatest = false, Map<String, Object?>? filters}) async =>
      page > 1 ? const [] : _novels();

  @override
  Future<List<NovelItem>> searchNovels(String pluginId, String term, int page) async {
    if (page > 1) return const [];
    final words = term.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    return [
      for (final n in await _novels())
        if (words.every(n.name.toLowerCase().contains)) n,
    ];
  }

  @override
  Future<SourceNovel> parseNovel(String pluginId, String novelPath) => throw UnsupportedError('Reading EPUB files is not built yet.');

  @override
  Future<SourcePage> parsePage(String pluginId, String novelPath, String page) => throw UnsupportedError('Local novels have no chapter pages.');

  @override
  Future<String> parseChapter(String pluginId, String chapterPath) => throw UnsupportedError('Reading EPUB files is not built yet.');

  @override
  Future<String> resolveUrl(String pluginId, String path, {bool isNovel = false}) async => path;
}

/// Sends each call to the Local source or to the plugin host, by source id.
class SourceRouter implements SourceCalls {
  SourceRouter({required this.plugins, required this.local});
  final SourceCalls plugins;
  final SourceCalls local;

  SourceCalls _for(String pluginId) => pluginId == localPluginId ? local : plugins;

  @override
  Future<List<NovelItem>> popularNovels(String pluginId, int page, {bool showLatest = false, Map<String, Object?>? filters}) =>
      _for(pluginId).popularNovels(pluginId, page, showLatest: showLatest, filters: filters);

  @override
  Future<List<NovelItem>> searchNovels(String pluginId, String term, int page) => _for(pluginId).searchNovels(pluginId, term, page);

  @override
  Future<SourceNovel> parseNovel(String pluginId, String novelPath) => _for(pluginId).parseNovel(pluginId, novelPath);

  @override
  Future<SourcePage> parsePage(String pluginId, String novelPath, String page) => _for(pluginId).parsePage(pluginId, novelPath, page);

  @override
  Future<String> parseChapter(String pluginId, String chapterPath) => _for(pluginId).parseChapter(pluginId, chapterPath);

  @override
  Future<String> resolveUrl(String pluginId, String path, {bool isNovel = false}) => _for(pluginId).resolveUrl(pluginId, path, isNovel: isNovel);
}

/// Turning Local on and off, and the stored folder. Local shows as an
/// installed source while it is on, so the rest of the app treats it like one.
class LocalManager {
  LocalManager({required this.db, required this.access});
  final AppDatabase db;
  final FolderAccess access;

  Future<LocalSettings> settings() async => LocalSettings.fromJson(await db.settingsDao.getSetting(localSettingsKey));

  Stream<LocalSettings> watch() => db.settingsDao.watchSetting(localSettingsKey).map(LocalSettings.fromJson);

  Future<void> _save(LocalSettings s) => db.settingsDao.setSetting(localSettingsKey, s.toJson());

  /// Turns Local on. Without a folder it asks for one first; returns false
  /// (staying off) if the user cancels.
  Future<bool> enable() async {
    var s = await settings();
    if (s.folderId == null) {
      final picked = await access.pick();
      if (picked == null) return false;
      s = LocalSettings(enabled: true, folderId: picked.id, display: picked.display);
    } else {
      s = LocalSettings(enabled: true, folderId: s.folderId, display: s.display);
    }
    await _save(s);
    await db.sourcesDao.savePlugin(pluginId: localPluginId, name: 'Local', version: '1', code: '', site: s.display);
    return true;
  }

  /// Turns Local off, keeping the folder.
  Future<void> disable() async {
    final s = await settings();
    await _save(LocalSettings(enabled: false, folderId: s.folderId, display: s.display));
    await db.sourcesDao.uninstallPlugin(localPluginId);
  }

  /// Forgets the folder and turns Local off. Nothing is deleted from the folder, the library or progress.
  Future<void> clear() async {
    await db.settingsDao.setSetting(localSettingsKey, null);
    await db.sourcesDao.uninstallPlugin(localPluginId);
  }
}
