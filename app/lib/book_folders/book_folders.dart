import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:storage/storage.dart';

import 'epub.dart';
import 'folder_access.dart';
import 'book_folder_source.dart';
import 'webdav_folder_access.dart';

/// Where a book folder's files are.
enum BookFolderKind {
  device,
  webdav;

  static BookFolderKind parse(String s) => s == 'webdav' ? webdav : device;
}

/// A book folder as the app shows it (see docs/architecture/book-folders.md).
class BookFolderInfo {
  const BookFolderInfo({required this.id, required this.name, required this.kind, this.location, this.display, this.username, this.enabled = false, this.position = 0});

  factory BookFolderInfo.fromRow(BookFolderRow r) => BookFolderInfo(
      id: r.id, name: r.name, kind: BookFolderKind.parse(r.kind), location: r.location, display: r.display, username: r.username, enabled: r.enabled, position: r.position);

  /// Also its source id: [localFolderId] or `folder:<uuid>`.
  final String id;
  final String name;
  final BookFolderKind kind;

  /// A path or Android folder URI, or the WebDAV address.
  final String? location;

  /// Where it is, for people.
  final String? display;
  final String? username;
  final bool enabled;
  final int position;

  /// The line under the name: "On this device · primary:Books", "WebDAV · books.example.lan/".
  String get where => switch (kind) {
        BookFolderKind.device => display == null ? 'On this device' : 'On this device · $display',
        BookFolderKind.webdav => 'WebDAV · ${display ?? location ?? ''}',
      };
}

/// Small secrets kept outside the database (a WebDAV password).
abstract interface class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// The platform's secure storage: the Android Keystore, Windows Credential
/// Manager, the Keychain, the Linux keyring.
class PlatformSecretStore implements SecretStore {
  const PlatformSecretStore();
  static const _storage = FlutterSecureStorage();
  @override
  Future<String?> read(String key) => _storage.read(key: key);
  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);
  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Kept in memory (tests).
class MemorySecretStore implements SecretStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// Makes the access for a WebDAV book folder (tests use a short timeout).
typedef WebDavFactory = WebDavFolderAccess Function(Uri root, {String? username, String? password});

/// What adding or changing a WebDAV book folder found.
class WebDavResult {
  const WebDavResult(this.status, {this.id, this.message});
  final WebDavStatus status;

  /// The book folder's id, when it was saved.
  final String? id;

  /// Why it wasn't saved, for the user.
  final String? message;
  bool get ok => status == WebDavStatus.ok;
}

/// Every book folder: the records in Browse > Repositories, and the source
/// calls for each (the router sends every book-folder id here). Each enabled
/// folder has an installed-plugin row with its id, so Installed, the library
/// and global search treat it like any source.
class BookFolders implements SourceCalls {
  BookFolders({
    required this.db,
    required this.deviceAccess,
    SecretStore? secrets,
    WebDavFactory? webDav,
    this.onLog,
    this.onDebug,
    this.onWarn,
  })  : secrets = secrets ?? const PlatformSecretStore(),
        _webDav = webDav ?? ((root, {username, password}) => WebDavFolderAccess(root: root, username: username, password: password, onLog: onLog));

  final AppDatabase db;

  /// Folders on this device (SAF on Android, plain files elsewhere).
  final FolderAccess deviceAccess;
  final SecretStore secrets;
  final WebDavFactory _webDav;
  final void Function(String message)? onLog;
  final void Function(String message)? onDebug;
  final void Function(String message)? onWarn;

  /// Each folder's source, with what it was made from, so a changed address or login makes a new one.
  final _sources = <String, ({String key, BookFolderSource source})>{};

  static String _passwordKey(String id) => 'book_folder_password:$id';

  Stream<List<BookFolderInfo>> watch() => db.sourcesDao.watchBookFolders().map((rows) => [for (final r in rows) BookFolderInfo.fromRow(r)]);

  Future<List<BookFolderInfo>> all() async => [for (final r in await db.sourcesDao.bookFolders()) BookFolderInfo.fromRow(r)];

  Future<BookFolderInfo?> byId(String id) async {
    final r = await db.sourcesDao.bookFolderById(id);
    return r == null ? null : BookFolderInfo.fromRow(r);
  }

  /// The source of one book folder.
  Future<BookFolderSource> sourceFor(String id) async {
    final f = await byId(id);
    if (f == null) throw const BookFolderUnavailable('This book folder was removed. Add it again in Browse > Repositories.');
    final password = f.kind == BookFolderKind.webdav ? await secrets.read(_passwordKey(id)) : null;
    final key = '${f.kind.name}|${f.location}|${f.username}|${password.hashCode}';
    final cached = _sources[id];
    if (cached != null && cached.key == key) return cached.source;
    _close(cached?.source);
    final FolderAccess access = f.kind == BookFolderKind.webdav && f.location != null
        ? _webDav(Uri.parse(f.location!), username: f.username, password: password)
        : deviceAccess;
    final source = BookFolderSource(
      access: access,
      sourceId: id,
      settings: () async {
        final now = await byId(id);
        // A server folder is listed from the address its connection was made for.
        final location = access is WebDavFolderAccess && now?.location != null ? access.root.toString() : now?.location;
        return BookFolderSettings(enabled: now?.enabled ?? false, folderId: location, display: now?.display, name: now?.name ?? 'Book folder');
      },
      store: DbBookFolderVolumeStore(db, folderId: id),
      onLog: onLog,
      onDebug: onDebug,
      onWarn: onWarn,
    );
    _sources[id] = (key: key, source: source);
    return source;
  }

  static void _close(BookFolderSource? s) {
    final a = s?.access;
    if (a is WebDavFolderAccess) a.close();
  }

  /// Whether a server folder can be used now; null for a device folder or
  /// one that can (see [BookFolderSource.unavailableReason]). [online] false
  /// answers without asking the server.
  Future<String?> serverUnavailable(String id, {bool online = true}) async {
    final f = await byId(id);
    if (f == null || f.kind != BookFolderKind.webdav) return null;
    if (!online) return "No network, so ${f.name} can't be reached.";
    return (await sourceFor(id)).unavailableReason();
  }

  /// Why a library update leaves a book folder's novels out this time, or
  /// null to check them. Only server folders are ever left out: offline, on
  /// mobile data (a new or changed volume is downloaded whole), or when the
  /// server can't be reached. A device folder is always checked.
  Future<String?> updateSkipReason(String id, {required bool online, required bool metered}) async {
    final f = await byId(id);
    if (f == null || f.kind != BookFolderKind.webdav) return null;
    if (!online) return 'no network';
    if (metered) return 'on mobile data; checked on Wi-Fi';
    final reason = await serverUnavailable(id);
    return reason == null ? null : "can't be reached";
  }

  /// The metadata of a book folder's source; named after the folder.
  Future<PluginMetadata> metadata(String id) async => BookFolderSource.metadataFor(id, (await byId(id))?.name ?? 'Book folder');

  // --- Source calls, by source id ---

  @override
  Future<List<NovelItem>> popularNovels(String pluginId, int page, {bool showLatest = false, Map<String, Object?>? filters}) async =>
      (await sourceFor(pluginId)).popularNovels(pluginId, page, showLatest: showLatest, filters: filters);

  @override
  Future<List<NovelItem>> searchNovels(String pluginId, String term, int page) async => (await sourceFor(pluginId)).searchNovels(pluginId, term, page);

  @override
  Future<SourceNovel> parseNovel(String pluginId, String novelPath) async => (await sourceFor(pluginId)).parseNovel(pluginId, novelPath);

  @override
  Future<SourcePage> parsePage(String pluginId, String novelPath, String page) async => (await sourceFor(pluginId)).parsePage(pluginId, novelPath, page);

  @override
  Future<String> parseChapter(String pluginId, String chapterPath) async => (await sourceFor(pluginId)).parseChapter(pluginId, chapterPath);

  @override
  Future<String> resolveUrl(String pluginId, String path, {bool isNovel = false}) async => path;

  /// The bytes of an image inside a book (`epub-image:…`), from whichever folder it is in.
  Future<Uint8List> imageBytes(String ref) async {
    final parts = BookFolderSource.parseImageRef(ref);
    if (parts == null) throw FormatException('Not a book image: $ref');
    return (await sourceFor(parts.sourceId)).imageBytes(ref);
  }

  /// See [BookFolderSource.takeChanged].
  Future<Set<String>> takeChanged(String id, String novelFolder) async => (await sourceFor(id)).takeChanged(novelFolder);

  /// See [BookFolderSource.takeRemapped].
  Future<Map<String, String>> takeRemapped(String id, String novelFolder) async => (await sourceFor(id)).takeRemapped(novelFolder);

  /// A volume's book, for View original.
  Future<EpubBook> originalBook(String id, String novel, String fileName) async => (await sourceFor(id)).originalBook(novel, fileName);

  /// How many volumes are remembered, in every book folder.
  Future<int> rememberedCount() => db.sourcesDao.bookFolderVolumeCount();

  /// Forgets what every book folder has read (see [BookFolderSource.forgetScanned]).
  Future<void> forgetScanned() async {
    await db.sourcesDao.clearBookFolderVolumes();
    for (final s in _sources.values) {
      await s.source.forgetScanned();
    }
  }

  // --- Managing the records ---

  Future<String> _newId() async => 'folder:${db.newId()}';

  Future<void> _install(BookFolderInfo f) =>
      db.sourcesDao.savePlugin(pluginId: f.id, name: f.name, version: '1', code: '', site: f.where);

  /// Adds a folder on this device: asks for the folder, and saves it turned
  /// on. Returns its id, or null if the user cancelled.
  Future<String?> addDevice(String name) async {
    final picked = await deviceAccess.pick();
    if (picked == null) return null;
    final id = await _newId();
    await db.sourcesDao.saveBookFolder(BookFolderCompanion.insert(
      id: id,
      name: name.trim(),
      kind: BookFolderKind.device.name,
      location: Value(picked.id),
      display: Value(picked.display),
      enabled: const Value(true),
      position: await db.sourcesDao.nextBookFolderPosition(),
    ));
    await _install((await byId(id))!);
    return id;
  }

  /// The address as stored: `https://`, ending with `/`; null if it can't be one.
  static Uri? normalizeAddress(String text) {
    var t = text.trim();
    if (t.isEmpty) return null;
    if (!t.contains('://')) t = 'https://$t';
    final u = Uri.tryParse(t);
    if (u == null || u.host.isEmpty || u.scheme != 'https') return null;
    return u.replace(path: u.path.endsWith('/') ? u.path : '${u.path}/', query: null, fragment: null);
  }

  /// Checks a WebDAV address with this login, without saving anything.
  Future<WebDavResult> checkWebDav(String address, {String? username, String? password}) async {
    final root = normalizeAddress(address);
    if (root == null) return const WebDavResult(WebDavStatus.notWebDav, message: 'Enter an https:// address.');
    final access = _webDav(root, username: _blankToNull(username), password: password);
    try {
      final status = await access.check();
      return WebDavResult(status, message: _explain(status, access.display));
    } finally {
      access.close();
    }
  }

  static String? _explain(WebDavStatus s, String where) => switch (s) {
        WebDavStatus.ok => null,
        WebDavStatus.unauthorized => '$where asks for a login, or refused this one.',
        WebDavStatus.notFound => 'There is no folder at $where.',
        WebDavStatus.notWebDav => '$where answered, but not as a WebDAV folder.',
        WebDavStatus.unreachable => '$where can\'t be reached. Check the address, and that this device is on a network that reaches it.',
      };

  static String? _blankToNull(String? s) => (s == null || s.trim().isEmpty) ? null : s.trim();

  /// Adds a WebDAV folder after checking it; saved turned on only if the check passed.
  Future<WebDavResult> addWebDav(String name, String address, {String? username, String? password}) async {
    final checked = await checkWebDav(address, username: username, password: password);
    if (!checked.ok) return checked;
    final root = normalizeAddress(address)!;
    final id = await _newId();
    final user = _blankToNull(username);
    if (user != null && (password ?? '').isNotEmpty) await secrets.write(_passwordKey(id), password!);
    await db.sourcesDao.saveBookFolder(BookFolderCompanion.insert(
      id: id,
      name: name.trim(),
      kind: BookFolderKind.webdav.name,
      location: Value(root.toString()),
      display: Value(WebDavFolderAccess.displayOf(root)),
      username: Value(user),
      enabled: const Value(true),
      position: await db.sourcesDao.nextBookFolderPosition(),
    ));
    await _install((await byId(id))!);
    return WebDavResult(WebDavStatus.ok, id: id);
  }

  /// Changes a WebDAV folder's address or login after checking them. A null
  /// [password] keeps the saved one.
  Future<WebDavResult> editWebDav(String id, {required String name, required String address, String? username, String? password}) async {
    final f = await byId(id);
    if (f == null) return const WebDavResult(WebDavStatus.notFound, message: 'This book folder was removed.');
    final user = _blankToNull(username);
    final pass = user == null ? null : (password ?? await secrets.read(_passwordKey(id)));
    final checked = await checkWebDav(address, username: user, password: pass);
    if (!checked.ok) return checked;
    final root = normalizeAddress(address)!;
    if (user != null && (pass ?? '').isNotEmpty) {
      await secrets.write(_passwordKey(id), pass!);
    } else {
      await secrets.delete(_passwordKey(id));
    }
    await db.sourcesDao.saveBookFolder(BookFolderCompanion(
      id: Value(id),
      name: Value(name.trim()),
      kind: Value(f.kind.name),
      location: Value(root.toString()),
      display: Value(WebDavFolderAccess.displayOf(root)),
      username: Value(user),
      enabled: Value(f.enabled),
      position: Value(f.position),
    ));
    if (f.enabled) await _install((await byId(id))!);
    return WebDavResult(WebDavStatus.ok, id: id);
  }

  /// Picks another folder on this device for [id]; false if cancelled.
  Future<bool> changeDeviceFolder(String id) async {
    final f = await byId(id);
    if (f == null) return false;
    final picked = await deviceAccess.pick();
    if (picked == null) return false;
    await db.sourcesDao.saveBookFolder(_companion(f, location: picked.id, display: picked.display));
    if (f.enabled) await _install((await byId(id))!);
    return true;
  }

  Future<void> rename(String id, String name) async {
    final f = await byId(id);
    if (f == null || name.trim().isEmpty) return;
    await db.sourcesDao.saveBookFolder(_companion(f, name: name.trim()));
    if (f.enabled) await _install((await byId(id))!);
  }

  /// Turns a folder on or off. Off hides its source and keeps the location.
  /// A device folder with no location asks for one; false if cancelled.
  Future<bool> setEnabled(String id, bool enabled) async {
    var f = await byId(id);
    if (f == null) return false;
    if (enabled && f.location == null) {
      if (f.kind != BookFolderKind.device) return false;
      final picked = await deviceAccess.pick();
      if (picked == null) return false;
      await db.sourcesDao.saveBookFolder(_companion(f, location: picked.id, display: picked.display));
      f = (await byId(id))!;
    }
    await db.sourcesDao.saveBookFolder(_companion(f, enabled: enabled));
    if (enabled) {
      await _install((await byId(id))!);
    } else {
      await db.sourcesDao.uninstallPlugin(id);
    }
    return true;
  }

  /// Forgets a folder: its location, login and what was read of its files.
  /// Nothing is deleted from the folder, the library or progress; its novels
  /// can't be opened until a folder is set up again.
  Future<void> delete(String id) async {
    final f = await byId(id);
    await db.sourcesDao.deleteBookFolder(id);
    await db.sourcesDao.uninstallPlugin(id);
    _close(_sources.remove(id)?.source);
    if (f?.kind == BookFolderKind.webdav) {
      try {
        await secrets.delete(_passwordKey(id));
      } on Object catch (e) {
        onWarn?.call('Book folders: the saved password of "${f!.name}" could not be removed: $e');
      }
    }
  }

  BookFolderCompanion _companion(BookFolderInfo f, {String? name, String? location, String? display, bool? enabled}) => BookFolderCompanion(
        id: Value(f.id),
        name: Value(name ?? f.name),
        kind: Value(f.kind.name),
        location: Value(location ?? f.location),
        display: Value(display ?? f.display),
        username: Value(f.username),
        enabled: Value(enabled ?? f.enabled),
        position: Value(f.position),
      );
}
