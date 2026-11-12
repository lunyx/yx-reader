import 'dart:typed_data';

import 'package:plugin_host/plugin_host.dart';
import 'package:storage/storage.dart';

import 'epub.dart';
import 'folder_access.dart';
import 'zip_reader.dart';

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

  /// Chapter paths look like `folder/file.epub` + `|` + the place in the file.
  static const _separator = '|';

  Future<FolderEntry> _root() async {
    final s = await settings();
    final folder = s.folderId;
    if (!s.enabled || folder == null) throw const LocalFolderUnavailable('The Local folder is not set.');
    if (!await access.canOpen(folder)) {
      throw LocalFolderUnavailable('The Local folder can\'t be opened: ${s.display ?? folder}. It may have been removed, or access was revoked.');
    }
    return FolderEntry(id: folder, name: s.display ?? '', isDir: true);
  }

  Future<List<FolderEntry>> _volumeFiles(String novelFolder) async {
    final root = await _root();
    final dir = (await access.list(root.id)).where((e) => e.isDir && e.name == novelFolder).firstOrNull;
    if (dir == null) throw LocalFolderUnavailable('The folder "$novelFolder" is not in the Local folder any more.');
    return [for (final e in await access.list(dir.id)) if (!e.isDir && e.name.toLowerCase().endsWith('.epub')) e];
  }

  // The last few books opened, so reading chapters of one doesn't parse it each time.
  final _open = <String, EpubBook>{};

  Future<EpubBook> _book(FolderEntry file) async {
    final key = '${file.id}|${file.size}|${file.modified?.millisecondsSinceEpoch}';
    final cached = _open.remove(key);
    if (cached != null) return _open[key] = cached; // most recent last
    final book = await EpubBook.open(_FolderRange(access, file));
    _open[key] = book;
    while (_open.length > 4) {
      _open.remove(_open.keys.first);
    }
    return book;
  }

  @override
  Future<SourceNovel> parseNovel(String pluginId, String novelPath) async {
    final files = await _volumeFiles(novelPath);
    if (files.isEmpty) throw LocalFolderUnavailable('No EPUB files in "$novelPath".');
    final volumes = <({FolderEntry file, EpubBook book})>[];
    final problems = <String>[];
    for (final f in files) {
      try {
        volumes.add((file: f, book: await _book(f)));
      } on Object catch (e) {
        problems.add('${f.name}: $e'); // one damaged file doesn't hide the others
      }
    }
    if (volumes.isEmpty) throw FormatException(problems.join('\n'));
    // The books' own series order if they all give one, else their file names in natural order.
    final byIndex = volumes.every((v) => v.book.seriesIndex != null);
    volumes.sort((a, b) {
      final c = byIndex ? a.book.seriesIndex!.compareTo(b.book.seriesIndex!) : 0;
      return c != 0 ? c : compareNatural(a.file.name, b.file.name);
    });
    final authors = volumes.map((v) => v.book.creators.firstOrNull).whereType<String>().toSet();
    return SourceNovel(
      path: novelPath,
      name: novelPath,
      // The first volume that names a cover image.
      cover: volumes.where((v) => v.book.coverPath != null).map((v) => imageRef('$novelPath/${v.file.name}', v.book.coverPath!)).firstOrNull,
      author: authors.isEmpty ? null : authors.join(', '),
      chapters: [
        for (final v in volumes)
          for (final c in v.book.chapters)
            ChapterItem(name: c.title, path: '$novelPath/${v.file.name}$_separator${c.key}', page: _volumeName(v.file.name)),
      ],
    );
  }

  /// A volume is shown under its file's name without ".epub".
  static String _volumeName(String fileName) => fileName.substring(0, fileName.length - '.epub'.length);

  @override
  Future<SourcePage> parsePage(String pluginId, String novelPath, String page) => throw UnsupportedError('Local novels have no chapter pages.');

  @override
  Future<String> parseChapter(String pluginId, String chapterPath) async {
    final bar = chapterPath.indexOf(_separator);
    final slash = chapterPath.indexOf('/');
    if (bar < 0 || slash < 0 || slash > bar) throw FormatException('Not a local chapter: $chapterPath');
    final novel = chapterPath.substring(0, slash), fileName = chapterPath.substring(slash + 1, bar), key = chapterPath.substring(bar + 1);
    final file = (await _volumeFiles(novel)).where((f) => f.name == fileName).firstOrNull;
    if (file == null) throw LocalFolderUnavailable('"$fileName" is not in the folder "$novel" any more.');
    final book = await _book(file);
    final chapter = book.chapters.where((c) => c.key == key).firstOrNull;
    if (chapter == null) throw LocalFolderUnavailable('This chapter is no longer in "$fileName" (the file changed).');
    return book.chapterHtml(chapter, imageRef: (zipPath) => imageRef('$novel/$fileName', zipPath));
  }

  static const _imagePrefix = 'epub-image:';

  /// A reference to an image inside a book, as chapters carry it.
  static String imageRef(String novelAndFile, String zipPath) => '$_imagePrefix$novelAndFile$_separator$zipPath';

  /// The bytes of an image of a book, from a reference made by [imageRef].
  Future<Uint8List> imageBytes(String ref) async {
    if (!ref.startsWith(_imagePrefix)) throw FormatException('Not a local image: $ref');
    final rest = ref.substring(_imagePrefix.length);
    final bar = rest.indexOf(_separator), slash = rest.indexOf('/');
    if (bar < 0 || slash < 0 || slash > bar) throw FormatException('Not a local image: $ref');
    final novel = rest.substring(0, slash), fileName = rest.substring(slash + 1, bar);
    final file = (await _volumeFiles(novel)).where((f) => f.name == fileName).firstOrNull;
    if (file == null) throw LocalFolderUnavailable('"$fileName" is not in the folder "$novel" any more.');
    return (await _book(file)).readEntry(rest.substring(bar + 1));
  }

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

/// A file in the Local folder, read in pieces through [FolderAccess].
class _FolderRange implements RangeSource {
  _FolderRange(this.access, this.file);
  final FolderAccess access;
  final FolderEntry file;
  @override
  int get length => file.size;
  @override
  Future<Uint8List> read(int start, int count) => access.readRange(file.id, start, count);
}
