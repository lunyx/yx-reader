import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:convert/convert.dart' show AccumulatorSink;
import 'package:crypto/crypto.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:storage/storage.dart';

import 'epub.dart';
import 'folder_access.dart';
import 'webdav_folder_access.dart';
import 'zip_reader.dart';

/// The first book folder's source id (it was the built-in Local source); no
/// plugin may use it. Book folders added later are `folder:<uuid>`.
const localFolderId = 'local';

/// Whether a source id is a book folder's rather than a plugin's.
bool isBookFolder(String? sourceId) => sourceId != null && (sourceId == localFolderId || sourceId.startsWith('folder:'));

/// What a book folder's source reads from its row: whether it is on, the
/// folder, and the names shown. Turning it off keeps the folder.
class BookFolderSettings {
  const BookFolderSettings({this.enabled = false, this.folderId, this.display, this.name = 'Book folder'});
  final bool enabled;

  /// The book folder's name ("Phone", "NAS"), used in messages.
  final String name;

  /// What [FolderAccess] needs to reach the folder (a path or a document URI).
  final String? folderId;

  /// The folder's location, for the user.
  final String? display;

}

/// The folder is not set, or it can't be opened (removed, access revoked).
class BookFolderUnavailable implements Exception {
  const BookFolderUnavailable(this.reason);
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

/// What was last read of one EPUB: its fingerprint and parsed structure.
class StoredVolume {
  const StoredVolume({required this.fileName, required this.size, required this.modifiedMs, required this.sha256, required this.book, this.missing = false});
  final String fileName;

  /// Bytes; -1 when the folder didn't say.
  final int size;

  /// Milliseconds since the epoch; null when the folder didn't say.
  final int? modifiedMs;
  final String sha256;

  /// [EpubBook.toJson] of the book.
  final Map<String, Object?> book;
  final bool missing;

  StoredVolume copyWith({int? size, int? modifiedMs, bool? missing}) =>
      StoredVolume(fileName: fileName, size: size ?? this.size, modifiedMs: modifiedMs ?? this.modifiedMs, sha256: sha256, book: book, missing: missing ?? this.missing);
}

/// Where a book folder's source keeps [StoredVolume]s between refreshes.
abstract interface class BookFolderVolumeStore {
  Future<List<StoredVolume>> volumes(String novelFolder);
  Future<void> save(String novelFolder, StoredVolume volume);
  Future<void> setMissing(String novelFolder, Iterable<String> fileNames, {required bool missing});
  Future<void> delete(String novelFolder, String fileName);

  /// The novel folders this book folder has read volumes of.
  Future<List<String>> novelFolders();

  /// How many volumes are remembered (by every book folder).
  Future<int> count();

  /// Forgets all of them (of every book folder).
  Future<void> clear();
}

/// Kept in memory only (tests, or before a database is attached).
class MemoryBookFolderVolumeStore implements BookFolderVolumeStore {
  final _rows = <String, Map<String, StoredVolume>>{};
  @override
  Future<List<StoredVolume>> volumes(String novelFolder) async => [...?_rows[novelFolder]?.values];
  @override
  Future<void> save(String novelFolder, StoredVolume volume) async => (_rows[novelFolder] ??= {})[volume.fileName] = volume;
  @override
  Future<void> delete(String novelFolder, String fileName) async => _rows[novelFolder]?.remove(fileName);
  @override
  Future<List<String>> novelFolders() async => [for (final e in _rows.entries) if (e.value.isNotEmpty) e.key];
  @override
  Future<int> count() async => _rows.values.fold<int>(0, (n, m) => n + m.length);
  @override
  Future<void> clear() async => _rows.clear();
  @override
  Future<void> setMissing(String novelFolder, Iterable<String> fileNames, {required bool missing}) async {
    for (final n in fileNames) {
      final v = _rows[novelFolder]?[n];
      if (v != null) _rows[novelFolder]![n] = v.copyWith(missing: missing);
    }
  }
}

/// Kept in the app's database (`book_folder_volume`), for one book folder.
class DbBookFolderVolumeStore implements BookFolderVolumeStore {
  DbBookFolderVolumeStore(this.db, {this.folderId = localFolderId});
  final AppDatabase db;
  final String folderId;

  @override
  Future<List<StoredVolume>> volumes(String novelFolder) async => [
        for (final r in await db.sourcesDao.bookFolderVolumes(folderId, novelFolder))
          StoredVolume(
              fileName: r.fileName,
              size: r.size,
              modifiedMs: r.modifiedMs,
              sha256: r.sha256,
              book: jsonDecode(r.book) as Map<String, Object?>,
              missing: r.missing),
      ];

  @override
  Future<void> save(String novelFolder, StoredVolume v) => db.sourcesDao.saveBookFolderVolume(BookFolderVolumeRow(
      folderId: folderId,
      novelFolder: novelFolder, fileName: v.fileName, size: v.size, modifiedMs: v.modifiedMs, sha256: v.sha256, book: jsonEncode(v.book), missing: v.missing));

  @override
  Future<void> delete(String novelFolder, String fileName) => db.sourcesDao.deleteBookFolderVolume(folderId, novelFolder, fileName);

  @override
  Future<List<String>> novelFolders() => db.sourcesDao.bookFolderNovelFolders(folderId);

  @override
  Future<int> count() => db.sourcesDao.bookFolderVolumeCount();

  @override
  Future<void> clear() => db.sourcesDao.clearBookFolderVolumes();

  @override
  Future<void> setMissing(String novelFolder, Iterable<String> fileNames, {required bool missing}) =>
      db.sourcesDao.setBookFolderVolumesMissing(folderId, novelFolder, fileNames, missing: missing);
}

/// Novels from a folder of EPUBs: one subfolder per novel, one EPUB per
/// volume. A refresh lists the folder and compares each file's size and
/// modified time with what was last read; only a file where either differs is
/// hashed, and only one whose hash differs is parsed again. A file that has
/// gone is kept (marked missing) so progress is not lost.
class BookFolderSource implements SourceCalls {
  BookFolderSource({required this.access, required this.settings, this.sourceId = localFolderId, BookFolderVolumeStore? store, this.onLog, this.onDebug, this.onWarn, this.stallTimeout = const Duration(seconds: 60)}) : _store = store ?? MemoryBookFolderVolumeStore();

  /// The book folder's source id: [localFolderId] or `folder:<uuid>`.
  final String sourceId;

  /// Where what was read, and how long it took, goes (the app log, always kept).
  final void Function(String message)? onLog;

  /// Files that couldn't be read, and why (kept in the app log as warnings).
  final void Function(String message)? onWarn;

  /// A read that delivers nothing for this long is given up (a cloud-backed
  /// folder gone offline would otherwise hold the refresh forever).
  final Duration stallTimeout;

  /// Routine lines, such as a refresh that found everything unchanged (kept only with debug logging).
  final void Function(String message)? onDebug;

  /// Files read in full so far, to tell a refresh that read something from one that didn't.
  var _reads = 0;

  final FolderAccess access;
  final Future<BookFolderSettings> Function() settings;
  final BookFolderVolumeStore _store;

  /// What the app needs to know about a book folder's source, like a plugin's metadata.
  static PluginMetadata metadataFor(String id, String name) => PluginMetadata(
        id: id,
        name: name,
        site: '',
        version: '1',
        methods: const {'popularNovels', 'searchNovels', 'parseNovel', 'parseChapter'},
      );

  /// The log's prefix: the folder's name.
  Future<String> _tag() async => (await settings()).name;

  /// The novels: the root's subfolders, in natural order. A server folder
  /// that can't be reached lists the novels it was last seen with, so
  /// browsing away from home isn't an empty page.
  Future<List<NovelItem>> _novels() async {
    final List<String> names;
    try {
      names = [for (final e in await _listRoot()) if (e.isDir) e.name];
    } on BookFolderUnavailable {
      if (access is! WebDavFolderAccess) rethrow;
      final remembered = await _store.novelFolders();
      if (remembered.isEmpty) rethrow;
      return _items(remembered);
    }
    return _items(names);
  }

  // A novel read before shows its cover in lists too; one never opened has none until it is.
  Future<List<NovelItem>> _items(List<String> names) async => [
        for (final n in [...names]..sort(compareNatural)) NovelItem(name: n, path: n, cover: _coverOf(n, await _store.volumes(n))),
      ];

  /// The book folder's top level. An empty one, while novels were read from
  /// it before, means it isn't available (a server serving a mount point
  /// that dropped, storage that isn't mounted), not that everything was
  /// deleted, so nothing gets marked missing.
  Future<List<FolderEntry>> _listRoot() async {
    final root = await _root();
    final entries = await access.list(root.id);
    if (entries.isEmpty && (await _store.novelFolders()).isNotEmpty) {
      throw BookFolderUnavailable(_unavailable(await settings(), empty: true));
    }
    return entries;
  }

  /// Why the folder can't be used now, for a quiet note; null if it can.
  Future<String?> unavailableReason() async {
    try {
      await _listRoot();
      return null;
    } on BookFolderUnavailable catch (e) {
      return e.reason;
    } on Object catch (e) {
      return "${(await settings()).name} can't be read: $e";
    }
  }

  /// Why the folder can't be opened, for the user.
  String _unavailable(BookFolderSettings s, {bool empty = false}) => empty
      ? '"${s.name}" is empty right now: ${s.display ?? s.folderId}. If it is a mounted drive or share, it may not be mounted.'
      : access is WebDavFolderAccess
          ? '"${s.name}" can\'t be reached: ${s.display ?? s.folderId}. The server may be off, or not on this network, or the login was refused.'
          : 'The book folder "${s.name}" can\'t be opened: ${s.display ?? s.folderId}. It may have been removed, or access was revoked.';

  /// The cover of the first volume (in reading order) that names a cover image.
  String? _coverOf(String novelFolder, List<StoredVolume> stored) {
    final infos = [for (final v in stored) (name: v.fileName, info: EpubBook.summaryOf(v.book))];
    final byIndex = infos.isNotEmpty && infos.every((v) => v.info.seriesIndex != null);
    infos.sort((a, b) {
      final c = byIndex ? a.info.seriesIndex!.compareTo(b.info.seriesIndex!) : 0;
      return c != 0 ? c : compareNatural(a.name, b.name);
    });
    return infos.where((v) => v.info.coverPath != null).map((v) => _ref('$novelFolder/${v.name}', v.info.coverPath!)).firstOrNull;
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
    if (!s.enabled || folder == null) throw BookFolderUnavailable('The book folder "${s.name}" is not set up.');
    if (!await access.canOpen(folder)) throw BookFolderUnavailable(_unavailable(s));
    return FolderEntry(id: folder, name: s.display ?? '', isDir: true);
  }

  Future<List<FolderEntry>> _volumeFiles(String novelFolder) async {
    final dir = (await _listRoot()).where((e) => e.isDir && e.name == novelFolder).firstOrNull;
    if (dir == null) throw BookFolderUnavailable('The folder "$novelFolder" is not in "${(await settings()).name}" any more.');
    return [for (final e in await access.list(dir.id)) if (!e.isDir && e.name.toLowerCase().endsWith('.epub')) e];
  }

  // The last few books opened, so reading chapters of one doesn't open its zip each time.
  final _open = <String, EpubBook>{};
  final _changed = <String, Set<String>>{};

  /// The volumes whose content changed since the last call (and so were read
  /// again), for a novel's folder. The app drops their saved chapters.
  Set<String> takeChanged(String novelFolder) => _changed.remove(novelFolder) ?? {};

  final _remapped = <String, Map<String, String>>{};

  /// Chapters found again under a new path since the last call (a renamed
  /// file, or a book rebuilt with other internal names): old path to new, for
  /// a novel's folder. The app moves reading progress and saved copies across.
  Map<String, String> takeRemapped(String novelFolder) => _remapped.remove(novelFolder) ?? {};

  static String _norm(String title) => title.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

  /// For a book that was read again: which of its new chapters are the ones
  /// whose key vanished. By identical title first (in order, so repeated titles
  /// pair up), then, if the same number are left on both sides, by position.
  static Map<String, String> chapterKeyMapping(EpubSummary old, EpubSummary current) {
    final oldKeys = {for (final c in old.chapters) c.key}, newKeys = {for (final c in current.chapters) c.key};
    final lost = [for (final c in old.chapters) if (!newKeys.contains(c.key)) c];
    final fresh = [for (final c in current.chapters) if (!oldKeys.contains(c.key)) c];
    final taken = <int>{};
    final map = <String, String>{};
    final unmatched = <({String title, String key})>[];
    for (final o in lost) {
      final at = fresh.indexWhere((f) => !taken.contains(fresh.indexOf(f)) && _norm(f.title) == _norm(o.title));
      if (at < 0) {
        unmatched.add(o);
      } else {
        taken.add(at);
        map[o.key] = fresh[at].key;
      }
    }
    final rest = [for (var i = 0; i < fresh.length; i++) if (!taken.contains(i)) fresh[i]];
    if (unmatched.isNotEmpty && unmatched.length == rest.length) {
      for (var i = 0; i < rest.length; i++) {
        map[unmatched[i].key] = rest[i].key;
      }
    }
    return map;
  }

  /// How many volumes are remembered (fingerprint and parsed book).
  Future<int> rememberedCount() => _store.count();

  /// Forgets what was read of every volume, so the next refresh reads them all
  /// again as on the first import. Progress, bookmarks and downloads are kept:
  /// they are keyed by chapter path, which comes out the same.
  Future<void> forgetScanned() async {
    await _store.clear();
    _open.clear();
    _changed.clear();
    _remapped.clear();
  }

  static String _seconds(Stopwatch w) => (w.elapsedMilliseconds / 1000).toStringAsFixed(2);
  static String _megabytes(int bytes) => bytes < 0 ? '? MB' : '${(bytes / 1048576).toStringAsFixed(1)} MB';

  /// Whether the file looks as it did when it was last read: size and modified
  /// time, the ones the folder gave. With neither, nothing can be compared.
  static bool _looksSame(StoredVolume s, FolderEntry f) {
    final sizeKnown = f.size >= 0 && s.size >= 0;
    final timeKnown = f.modified != null && s.modifiedMs != null;
    if (!sizeKnown && !timeKnown) return false;
    if (sizeKnown && f.size != s.size) return false;
    if (timeKnown && f.modified!.millisecondsSinceEpoch != s.modifiedMs) return false;
    return true;
  }

  /// Files up to this size are read into memory in one pass, then hashed and
  /// parsed from there in a background isolate: one pass over the file instead
  /// of one for the hash and hundreds of slow small reads for the pages, and the
  /// work doesn't hold up the screen. Bigger ones are streamed and hashed here.
  static const _bufferLimit = 96 * 1024 * 1024;

  /// Reads the whole file. Its bytes if small enough (the hash is then worked out
  /// elsewhere); otherwise only its SHA-256 and length, counted as it is read
  /// (some folders don't say how big a file is).
  Future<({int length, Uint8List? bytes, String? hash})> _readAll(FolderEntry file) async {
    var kept = file.size <= _bufferLimit ? BytesBuilder(copy: false) : null;
    ByteConversionSink? input;
    final digest = AccumulatorSink<Digest>();
    void startHashing() {
      input = sha256.startChunkedConversion(digest);
    }

    if (kept == null) startHashing();
    var length = 0;
    const slice = 256 * 1024;
    await for (final chunk in access.openRead(file.id).timeout(stallTimeout, onTimeout: (sink) {
      sink.addError(TimeoutException('No data from ${file.name} for ${stallTimeout.inSeconds} s'));
      sink.close();
    })) {
      length += chunk.length;
      if (kept != null && length > _bufferLimit) {
        // Bigger than it said: hash what was kept, and from here on stream.
        startHashing();
        input!.add(kept.takeBytes());
        kept = null;
      }
      if (kept != null) {
        kept.add(chunk);
      } else {
        // A big chunk is fed in slices with a turn of the event loop between them: the screen keeps moving.
        for (var i = 0; i < chunk.length; i += slice) {
          final end = i + slice < chunk.length ? i + slice : chunk.length;
          input!.add(i == 0 && end == chunk.length ? chunk : chunk.sublist(i, end));
          if (chunk.length > slice) await Future<void>.delayed(Duration.zero);
        }
      }
    }
    if (kept != null) return (length: length, bytes: kept.takeBytes(), hash: null);
    input!.close();
    return (length: length, bytes: null, hash: digest.events.single.toString());
  }

  void _remember(String key, EpubBook book) {
    _open.remove(key);
    _open[key] = book; // most recent last
    while (_open.length > 4) {
      _open.remove(_open.keys.first);
    }
  }

  static String _cacheKey(FolderEntry file) => '${file.id}|${file.size}|${file.modified?.millisecondsSinceEpoch}';

  /// What to use for [file] now: the stored read if the file looks the same,
  /// else after hashing it the stored read if the content is the same, else
  /// the file read again (and noted as changed if it had been read before).
  Future<StoredVolume> _current(String novelFolder, FolderEntry file, StoredVolume? stored) {
    // Two callers asking about the same file at once share one read.
    final key = '$novelFolder/${file.name}';
    return _reading[key] ??= _currentNow(novelFolder, file, stored).whenComplete(() {
      _reading.remove(key); // block body: returning the removed future would make it await itself
    });
  }

  final _reading = <String, Future<StoredVolume>>{};

  Future<StoredVolume> _currentNow(String novelFolder, FolderEntry file, StoredVolume? stored) async {
    if (stored != null && _looksSame(stored, file)) {
      if (stored.missing) {
        await _store.setMissing(novelFolder, [file.name], missing: false);
        return stored.copyWith(missing: false);
      }
      return stored;
    }
    try {
      final reading = Stopwatch()..start();
      final read = await _readAll(file);
      final readTime = _seconds(reading);
      final size = read.length; // what was actually read and hashed, not what the listing said a moment ago
      final working = Stopwatch()..start();
      String hash;
      Map<String, Object?>? bookJson;
      if (read.bytes case final bytes?) {
        final unchanged = stored?.sha256;
        // Moved to the other isolate, not copied: a big book isn't held in memory twice.
        final moved = TransferableTypedData.fromList([bytes]);
        final r = await Isolate.run(() => analyzeEpub(moved.materialize().asUint8List(), unchangedHash: unchanged));
        hash = r.hash;
        bookJson = r.book;
      } else {
        hash = read.hash!;
        if (stored == null || stored.sha256 != hash) bookJson = (await EpubBook.open(_FolderRange(access, file, size))).toJson();
      }
      if (bookJson == null) {
        // Copied or synced: same content, only the size or time changed.
        final updated = stored!.copyWith(size: size, modifiedMs: file.modified?.millisecondsSinceEpoch, missing: false);
        await _store.save(novelFolder, updated);
        _reads++;
        onLog?.call('${await _tag()}: ${file.name} (${_megabytes(size)}) looked different but is the same: read in $readTime s, hashed in ${_seconds(working)} s');
        return updated;
      }
      _reads++;
      onLog?.call('${await _tag()}: read ${file.name} (${_megabytes(size)}): read in $readTime s, hashed and parsed in ${_seconds(working)} s, '
          '${(bookJson['chapters']! as List).length} chapters, ${stored == null ? 'new' : 'changed'}');
      final row = StoredVolume(fileName: file.name, size: size, modifiedMs: file.modified?.millisecondsSinceEpoch, sha256: hash, book: bookJson);
      await _store.save(novelFolder, row);
      if (stored != null) {
        (_changed[novelFolder] ??= {}).add(file.name);
        // Chapters whose place in the file changed are still the same chapters: keep their progress.
        final moved = chapterKeyMapping(EpubBook.summaryOf(stored.book), EpubBook.summaryOf(row.book));
        (_remapped[novelFolder] ??= {}).addAll({for (final e in moved.entries) '$novelFolder/${file.name}$_separator${e.key}': '$novelFolder/${file.name}$_separator${e.value}'});
      }
      return row;
    } on Object catch (e) {
      // A file that can't be read now (half copied, damaged) keeps what was known of it.
      if (stored != null) {
        onWarn?.call('${await _tag()}: ${file.name} could not be read now, keeping what was known of it: $e');
        return stored;
      }
      rethrow;
    }
  }

  Future<EpubBook> _book(FolderEntry file, StoredVolume row) async {
    final key = _cacheKey(file);
    final cached = _open.remove(key);
    if (cached != null) return _open[key] = cached;
    final book = await EpubBook.fromJson(_FolderRange(access, file, row.size), row.book);
    _remember(key, book);
    return book;
  }

  @override
  Future<SourceNovel> parseNovel(String pluginId, String novelPath) async {
    final overall = Stopwatch()..start();
    final readsBefore = _reads;
    final files = await _volumeFiles(novelPath);
    final stored = {for (final v in await _store.volumes(novelPath)) v.fileName: v};
    final volumes = <({String name, StoredVolume row, EpubSummary info})>[];
    final problems = <String>[];
    for (final f in files) {
      try {
        final row = await _current(novelPath, f, stored[f.name]);
        volumes.add((name: f.name, row: row, info: EpubBook.summaryOf(row.book)));
      } on Object catch (e) {
        problems.add('${f.name}: $e'); // one damaged file doesn't hide the others
        onWarn?.call('${await _tag()}: ${f.name} could not be read: $e');
      }
    }
    // A file that has gone keeps its chapters, and your place in them.
    final present = {for (final f in files) f.name};
    final gone = [for (final v in stored.values) if (!present.contains(v.fileName)) v];
    // ... unless it was only renamed: a new file with the same content is that volume.
    for (final v in [...volumes]) {
      if (stored.containsKey(v.name)) continue; // not new
      final old = gone.where((g) => g.sha256 == v.row.sha256).firstOrNull;
      if (old == null) continue;
      gone.remove(old);
      await _store.delete(novelPath, old.fileName);
      final keys = {for (final c in v.info.chapters) c.key};
      (_remapped[novelPath] ??= {}).addAll({
        for (final c in EpubBook.summaryOf(old.book).chapters)
          if (keys.contains(c.key)) '$novelPath/${old.fileName}$_separator${c.key}': '$novelPath/${v.name}$_separator${c.key}',
      });
    }
    final newlyGone = [for (final v in gone) if (!v.missing) v.fileName];
    if (newlyGone.isNotEmpty) await _store.setMissing(novelPath, newlyGone, missing: true);
    for (final v in gone) {
      volumes.add((name: v.fileName, row: v, info: EpubBook.summaryOf(v.book)));
    }
    // Every open of a novel checks its folder: only say so out loud when something was read or went wrong.
    final summary = '${await _tag()}: $novelPath: ${files.length} files checked in ${_seconds(overall)} s'
        '${problems.isEmpty ? '' : ', ${problems.length} could not be read'}';
    (_reads != readsBefore || problems.isNotEmpty ? onLog : onDebug)?.call(summary);
    if (volumes.isEmpty) {
      throw problems.isEmpty ? BookFolderUnavailable('No EPUB files in "$novelPath".') : FormatException(problems.join('\n'));
    }
    // The books' own series order if they all give one, else their file names in natural order.
    final byIndex = volumes.every((v) => v.info.seriesIndex != null);
    volumes.sort((a, b) {
      final c = byIndex ? a.info.seriesIndex!.compareTo(b.info.seriesIndex!) : 0;
      return c != 0 ? c : compareNatural(a.name, b.name);
    });
    final authors = volumes.map((v) => v.info.creators.firstOrNull).whereType<String>().toSet();
    return SourceNovel(
      path: novelPath,
      name: novelPath,
      // The first volume that names a cover image.
      cover: volumes.where((v) => v.info.coverPath != null).map((v) => _ref('$novelPath/${v.name}', v.info.coverPath!)).firstOrNull,
      author: authors.isEmpty ? null : authors.join(', '),
      chapters: [
        for (final v in volumes)
          for (final c in v.info.chapters) ChapterItem(name: c.title, path: '$novelPath/${v.name}$_separator${c.key}', page: _volumeName(v.name)),
      ],
    );
  }

  /// A volume is shown under its file's name without ".epub".
  static String _volumeName(String fileName) => fileName.substring(0, fileName.length - '.epub'.length);

  /// The book for reading from: found in the folder, checked against what was
  /// last read (a changed file is read again), opened from its saved structure.
  Future<EpubBook> _bookOf(String novel, String fileName) async {
    final file = (await _volumeFiles(novel)).where((f) => f.name == fileName).firstOrNull;
    if (file == null) throw BookFolderUnavailable('"$fileName" is not in the folder "$novel" any more.');
    final stored = (await _store.volumes(novel)).where((v) => v.fileName == fileName).firstOrNull;
    final row = await _current(novel, file, stored);
    return _book(file, row);
  }

  @override
  Future<SourcePage> parsePage(String pluginId, String novelPath, String page) => throw UnsupportedError('Book folder novels have no chapter pages.');

  /// Splits a chapter path into its novel folder, volume file and place in the file; null if it isn't one.
  static ({String novel, String file, String key})? parseChapterPath(String chapterPath) {
    final bar = chapterPath.indexOf(_separator);
    final slash = chapterPath.indexOf('/');
    if (bar < 0 || slash < 0 || slash > bar) return null;
    return (novel: chapterPath.substring(0, slash), file: chapterPath.substring(slash + 1, bar), key: chapterPath.substring(bar + 1));
  }

  /// The volume's book, for showing the original.
  Future<EpubBook> originalBook(String novel, String fileName) => _bookOf(novel, fileName);

  @override
  Future<String> parseChapter(String pluginId, String chapterPath) async {
    final parts = parseChapterPath(chapterPath);
    if (parts == null) throw FormatException('Not a book folder chapter: $chapterPath');
    final (:novel, file: fileName, :key) = parts;
    final book = await _bookOf(novel, fileName);
    final chapter = book.chapters.where((c) => c.key == key).firstOrNull;
    if (chapter == null) throw BookFolderUnavailable('This chapter is no longer in "$fileName" (the file changed).');
    return book.chapterHtml(chapter, imageRef: (zipPath) => _ref('$novel/$fileName', zipPath));
  }

  static const _imagePrefix = 'epub-image:';

  /// A reference to an image inside a book, as chapters carry it:
  /// `epub-image:<novel>/<file>|<path in the zip>` for the first book folder
  /// (as before there were several), `epub-image:<source id>|<novel>/<file>|<path>`
  /// for the others. The first `|` coming before the first `/` tells them
  /// apart, since a novel and file always have a `/` between them.
  static String imageRef(String novelAndFile, String zipPath, {String sourceId = localFolderId}) =>
      '$_imagePrefix${sourceId == localFolderId ? '' : '$sourceId$_separator'}$novelAndFile$_separator$zipPath';

  String _ref(String novelAndFile, String zipPath) => imageRef(novelAndFile, zipPath, sourceId: sourceId);

  /// Which book folder an image reference is in, and the rest of it; null if it isn't one.
  static ({String sourceId, String novel, String file, String zipPath})? parseImageRef(String ref) {
    if (!ref.startsWith(_imagePrefix)) return null;
    var rest = ref.substring(_imagePrefix.length);
    var source = localFolderId;
    final firstBar = rest.indexOf(_separator), firstSlash = rest.indexOf('/');
    if (firstBar >= 0 && (firstSlash < 0 || firstBar < firstSlash)) {
      source = rest.substring(0, firstBar);
      rest = rest.substring(firstBar + 1);
    }
    final bar = rest.indexOf(_separator), slash = rest.indexOf('/');
    if (bar < 0 || slash < 0 || slash > bar) return null;
    return (sourceId: source, novel: rest.substring(0, slash), file: rest.substring(slash + 1, bar), zipPath: rest.substring(bar + 1));
  }

  /// The bytes of an image of a book, from a reference made by [imageRef].
  Future<Uint8List> imageBytes(String ref) async {
    final parts = parseImageRef(ref);
    if (parts == null) throw FormatException('Not a book image: $ref');
    return (await _bookOf(parts.novel, parts.file)).readEntry(parts.zipPath);
  }

  @override
  Future<String> resolveUrl(String pluginId, String path, {bool isNovel = false}) async => path;
}

/// Sends each call to the book folders or to the plugin host, by source id.
class SourceRouter implements SourceCalls {
  SourceRouter({required this.plugins, required this.bookFolders});
  final SourceCalls plugins;

  /// Every book folder (each call carries its source id).
  final SourceCalls bookFolders;

  SourceCalls _for(String pluginId) => isBookFolder(pluginId) ? bookFolders : plugins;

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

/// A file in a book folder, read in pieces through [FolderAccess].
class _FolderRange implements RangeSource {
  _FolderRange(this.access, this.file, this.length);
  final FolderAccess access;
  final FolderEntry file;
  @override
  final int length;
  @override
  Future<Uint8List> read(int start, int count) => access.readRange(file.id, start, count);
}
