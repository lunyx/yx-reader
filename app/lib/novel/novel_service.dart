import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:plugin_host/plugin_host.dart';
import 'package:storage/storage.dart';

import '../book_folders/book_folders.dart';
import '../book_folders/book_folder_source.dart' show isBookFolder;
import '../reader/content.dart' show imageSourcesOf;
import '../settings/app_settings.dart';
import 'image_store.dart';
import '../sources/plugin_manager.dart';

/// A chapter the account can't read yet: plugins mark these with 🔒 in the
/// name (Wuxia World, and a common LNReader plugin convention). Fetching one
/// gives a preview, which must not be saved as the chapter.
bool isLockedChapter(String name) => name.contains('🔒');

/// Fetching novels and chapters from plugins into the database and the
/// download store.
class NovelService {
  NovelService({required this.db, required this.plugins, required this.sources, this.bookFolders, required this.images, required this.downloadsDir});

  final AppDatabase db;

  /// Renews the source's saved login if it ran out, before it is fetched from; true if it was renewed just now.
  /// Set by the app (it needs a browser); null does nothing.
  Future<bool> Function(String pluginId)? prepareSource;
  final PluginManager plugins;

  /// Where chapter lists and text come from: plugins, or a book folder.
  final SourceCalls sources;

  /// The book folders, to learn which of its volumes changed.
  final BookFolders? bookFolders;

  /// Chapter images, kept with saved chapters.
  final ImageStore images;
  final Directory downloadsDir;

  /// Notable events for the app log.
  void Function(String message)? onLog;

  /// Called after any refresh (manual, library update, on open) that finds new
  /// chapters of a library novel; the app uses it for automatic download.
  /// Also called with chapters that just unlocked, and (Local) chapters whose
  /// volume file changed: their saved copy was dropped, so they are fetched again.
  Future<void> Function(NovelRow novel, List<String> paths)? onChaptersToDownload;

  SourceCalls get _host => sources;

  /// The stored novel for a source path, fetching it first if it's new.
  Future<String> openNovel(String pluginId, String path) async {
    final existing = await db.libraryDao.novelBySource(pluginId, path);
    if (existing != null) {
      await orderStoredChapters(existing.id);
      return existing.id;
    }
    return refreshNovel(pluginId, path);
  }

  /// Re-fetches details and the chapter list; returns the novel id.
  Future<String> refreshNovel(String pluginId, String path) async => (await refreshAndCount(pluginId, path)).id;

  /// Like [refreshNovel], also returning the chapters that are new since the
  /// last fetch (in reading order). For a library novel they're recorded for
  /// the Updates tab.
  Future<({String id, int newChapters, List<String> newPaths})> refreshAndCount(String pluginId, String path) {
    // Asked twice at once (a screen opened twice, an update and an open): one fetch, one result.
    final key = '$pluginId|$path';
    return _refreshing[key] ??= _refreshAndCount(pluginId, path).whenComplete(() {
      _refreshing.remove(key); // block body: returning the removed future would make it await itself
    });
  }

  final _refreshing = <String, Future<({String id, int newChapters, List<String> newPaths})>>{};

  /// Renews the source's login first if it ran out (by hand or on open; a library update did so already).
  Future<bool> _renewLogin(String pluginId) async {
    if (isBookFolder(pluginId)) return false;
    try {
      return await prepareSource?.call(pluginId) ?? false;
    } on Object {
      return false; // fetching goes on without it: locked chapters stay locked
    }
  }

  Future<({String id, int newChapters, List<String> newPaths})> _refreshAndCount(String pluginId, String path) async {
    await _renewLogin(pluginId);
    final meta = await plugins.ensureLoaded(pluginId);
    final n = await _host.parseNovel(pluginId, path);
    var chapters = n.chapters;
    if (meta.hasParsePage && (n.totalPages ?? 1) > 1) {
      // Paged chapter lists: fetch the remaining pages too.
      // A few pages at a time rather than all at once, which would burst the site.
      final pages = <SourcePage>[];
      for (var from = 2; from <= n.totalPages!; from += _pageBatch) {
        pages.addAll(await Future.wait([
          for (var p = from; p < from + _pageBatch && p <= n.totalPages!; p++) _host.parsePage(pluginId, path, '$p'),
        ]));
      }
      chapters = [
        ...chapters.map((c) => c.page == null ? _withPage(c, '1') : c),
        for (var i = 0; i < pages.length; i++) ...pages[i].chapters.map((c) => _withPage(c, '${i + 2}')),
      ];
    }
    // A book folder novel's volumes are already in their own order.
    if (!meta.hasParsePage && !isBookFolder(pluginId)) chapters = sideStoriesLast(chapters);
    final existing = await db.libraryDao.novelBySource(pluginId, path);
    final before = existing == null ? const <ChapterWithState>[] : await db.libraryDao.watchChapters(existing.id).first;
    final oldPaths = {for (final c in before) c.chapter.path};
    final wasLocked = {for (final c in before) if (isLockedChapter(c.chapter.name)) c.chapter.path};
    // Chapters of a book folder novel found again under a new path (a renamed file, a rebuilt book):
    // their progress and saved copies follow them, and they are not new chapters.
    final remap = isBookFolder(pluginId) ? (await bookFolders?.takeRemapped(pluginId, path) ?? const <String, String>{}) : const <String, String>{};
    if (remap.isNotEmpty && existing != null) {
      await db.libraryDao.remapChapterPaths(existing.id, remap);
      oldPaths.addAll(remap.values);
      onLog?.call('Kept the progress of ${remap.length} chapters of ${existing.name} that moved inside their files');
    }
    final id = await db.libraryDao.upsertNovel(NovelInput(
      pluginId: pluginId,
      path: path,
      name: n.name,
      cover: n.cover,
      summary: n.summary,
      author: n.author,
      artist: n.artist,
      status: n.status.label,
      genres: n.genres,
      totalPages: n.totalPages,
    ));
    await db.libraryDao.replaceChapters(id, [
      for (var i = 0; i < chapters.length; i++)
        ChapterInput(
          path: chapters[i].path,
          name: chapters[i].name,
          position: i,
          number: chapters[i].chapterNumber?.toDouble(),
          section: chapters[i].page ?? '1',
          releaseTime: chapters[i].releaseTime,
          scanlator: chapters[i].scanlator,
        ),
    ]);
    // Chapters unlocked since the last fetch: a saved copy is only the preview.
    final unlocked = [
      for (final c in chapters)
        if (wasLocked.contains(c.path) && !isLockedChapter(c.name)) c.path,
    ];
    if (unlocked.isNotEmpty) {
      final dropped = await deleteDownloads(id, unlocked);
      if (dropped > 0) onLog?.call('Deleted $dropped saved previews of chapters now unlocked');
    }
    final fresh = await _recordNew(existing, id, oldPaths, chapters);
    // Chapters of a local volume whose file changed: the saved copy is of the old text, so it is dropped.
    final changedFiles = isBookFolder(pluginId) ? (await bookFolders?.takeChanged(pluginId, path) ?? const <String>{}) : const <String>{};
    final rewritten = [
      for (final c in chapters)
        if (changedFiles.any((f) => c.path.startsWith('$path/$f|'))) c.path,
    ];
    if (rewritten.isNotEmpty) {
      final dropped = await deleteDownloads(id, rewritten);
      if (dropped > 0) onLog?.call('Deleted $dropped saved chapters of changed files in $path');
    }
    // New chapters, and unlocked or rewritten ones whose saved copy was just dropped, are what automatic download fetches.
    final toDownload = {...fresh, ...unlocked, ...rewritten}.toList();
    if (toDownload.isNotEmpty && existing != null && existing.inLibrary) {
      try {
        await onChaptersToDownload?.call(existing, toDownload);
      } catch (e) {
        onLog?.call('Handling new chapters of ${existing.name} failed: $e');
      }
    }
    return (id: id, newChapters: fresh.length, newPaths: fresh);
  }

  /// Paths in [chapters] that weren't there before. For a library novel
  /// they go to the Updates tab. Empty for a novel fetched for the first
  /// time, or when the source rewrote its chapter paths (almost none of the
  /// old chapters remain: all of them would look new).
  Future<List<String>> _recordNew(NovelRow? existing, String id, Set<String> oldPaths, List<ChapterItem> chapters) async {
    if (existing == null || oldPaths.isEmpty) return const [];
    final kept = chapters.where((c) => oldPaths.contains(c.path)).length;
    if (oldPaths.length >= 5 && kept < oldPaths.length * 0.2) {
      onLog?.call('${existing.name}: chapter paths changed (only $kept of ${oldPaths.length} remain); not counting new chapters');
      return const [];
    }
    final fresh = [for (final c in chapters) if (!oldPaths.contains(c.path)) c.path];
    if (fresh.isEmpty) return const [];
    if (existing.inLibrary) await db.updatesDao.record(id, fresh);
    return fresh;
  }

  /// [paths] without the chapters the account can't read yet (locked: only a
  /// preview is available, so there's nothing to download).
  Future<List<String>> downloadablePaths(String novelId, List<String> paths) async => [
        for (final p in paths)
          if (await db.libraryDao.chapterOf(novelId, p) case final c? when !isLockedChapter(c.name)) p,
      ];

  /// Moves chapter groups named like side stories (extras, specials, bonus,
  /// afterword) after the main story, as read chronologically (user, Nov 10
  /// 2026). Only named groups count (e.g. Wuxia World puts "Side Stories"
  /// first); chapter titles are not used, since words like "side" appear in
  /// ordinary titles. Main groups keep the source's order.
  static List<ChapterItem> sideStoriesLast(List<ChapterItem> chapters) {
    final side = <ChapterItem>[], main = <ChapterItem>[];
    for (final c in chapters) {
      (c.page != null && _sideGroup.hasMatch(c.page!) ? side : main).add(c);
    }
    return side.isEmpty || main.isEmpty ? chapters : [...main, ...side];
  }

  static final _sideGroup = RegExp(
      r'\b(side[\s-]*stor(y|ies)|extras?|specials?|bonus(es)?|after\s*words?|omake|gaidens?|illustrations?)\b',
      caseSensitive: false);

  /// Applies the side-stories-last order to a stored chapter list (lists
  /// saved before the rule existed), locally; a no-op when already in order.
  Future<void> orderStoredChapters(String novelId) async {
    if (isBookFolder((await db.libraryDao.novelById(novelId))?.pluginId)) return;
    final rows = await db.libraryDao.watchChapters(novelId).first;
    final side = <ChapterRow>[], main = <ChapterRow>[];
    var outOfOrder = false;
    for (final c in rows) {
      if (_sideGroup.hasMatch(c.chapter.section)) {
        side.add(c.chapter);
      } else {
        if (side.isNotEmpty) outOfOrder = true; // a main chapter after a side story
        main.add(c.chapter);
      }
    }
    if (!outOfOrder || main.isEmpty) return;
    final ordered = [...main, ...side];
    await db.libraryDao.replaceChapters(novelId, [
      for (var i = 0; i < ordered.length; i++)
        ChapterInput(
          path: ordered[i].path,
          name: ordered[i].name,
          position: i,
          number: ordered[i].number,
          section: ordered[i].section,
          releaseTime: ordered[i].releaseTime,
          scanlator: ordered[i].scanlator,
        ),
    ], fetched: false); // only re-sorted: not a fetch from the source
  }

  static const _pageBatch = 3;

  static ChapterItem _withPage(ChapterItem c, String page) => ChapterItem(
      name: c.name, path: c.path, chapterNumber: c.chapterNumber, releaseTime: c.releaseTime, page: page, scanlator: c.scanlator);

  /// A chapter's HTML: from downloads if present, else from the plugin. When
  /// [saveAsRead] is set, a fetched chapter is saved through the download store.
  Future<String> chapterHtml(NovelRow novel, String chapterPath, {bool saveAsRead = false}) async {
    final stored = await db.downloadsDao.downloadOf(novel.id, chapterPath);
    if (stored != null) {
      final file = File('${downloadsDir.path}/${stored.filePath}');
      if (await file.exists()) return utf8.decode(gzip.decode(await file.readAsBytes()));
      await db.downloadsDao.removeDownloads(novel.id, [chapterPath]);
      await images.sweep();
    }
    if (await _renewLogin(novel.pluginId) && await _locked(novel.id, chapterPath)) {
      // The login was just renewed but the chapter list still says locked: update it first.
      await refreshAndCount(novel.pluginId, novel.path);
    }
    await plugins.ensureLoaded(novel.pluginId);
    final html = await _host.parseChapter(novel.pluginId, chapterPath);
    if (saveAsRead && !await _locked(novel.id, chapterPath)) {
      await saveChapter(novel.id, chapterPath, html, DownloadOrigin.read, pluginId: novel.pluginId);
    }
    return html;
  }

  /// The chapter's saved copy (downloaded, or saved as you read), or null when there is
  /// none. Never fetched from the source: for TTS, which only runs on into chapters
  /// already on the device.
  Future<String?> storedChapterHtml(NovelRow novel, String chapterPath) async {
    final stored = await db.downloadsDao.downloadOf(novel.id, chapterPath);
    if (stored == null) return null;
    final file = File('${downloadsDir.path}/${stored.filePath}');
    if (!await file.exists()) return null;
    return utf8.decode(gzip.decode(await file.readAsBytes()));
  }

  /// Downloads a chapter for offline reading (manual: never evicted). A
  /// chapter already saved as read is kept and marked manual, not refetched.
  /// Returns false if it was already downloaded.
  Future<bool> downloadChapter(NovelRow novel, String chapterPath) async {
    final stored = await db.downloadsDao.downloadOf(novel.id, chapterPath);
    if (stored != null && await File('${downloadsDir.path}/${stored.filePath}').exists()) {
      if (stored.origin != DownloadOrigin.manual) await db.downloadsDao.markManual(novel.id, [chapterPath]);
      return false;
    }
    if (await _locked(novel.id, chapterPath)) throw StateError('Locked chapter: only a preview is available');
    await plugins.ensureLoaded(novel.pluginId);
    final html = await _host.parseChapter(novel.pluginId, chapterPath);
    await saveChapter(novel.id, chapterPath, html, DownloadOrigin.manual, pluginId: novel.pluginId, imagesNow: true);
    return true;
  }

  /// Fetches a chapter again and replaces the saved copy (e.g. it was edited
  /// on the site, or saved while locked). Keeps it a download if it was one.
  Future<void> downloadAgain(NovelRow novel, String chapterPath) async {
    if (await _locked(novel.id, chapterPath)) throw StateError('Locked chapter: only a preview is available');
    final old = await db.downloadsDao.downloadOf(novel.id, chapterPath);
    await plugins.ensureLoaded(novel.pluginId);
    final html = await _host.parseChapter(novel.pluginId, chapterPath);
    await saveChapter(novel.id, chapterPath, html, old?.origin ?? DownloadOrigin.manual, pluginId: novel.pluginId, imagesNow: true);
  }

  Future<bool> _locked(String novelId, String chapterPath) async {
    final c = await db.libraryDao.chapterOf(novelId, chapterPath);
    return c != null && isLockedChapter(c.name);
  }

  /// Deletes downloaded chapters (all of the novel's when [chapterPaths] is
  /// null), files and index entries. Returns how many were deleted.
  Future<int> deleteDownloads(String novelId, [Iterable<String>? chapterPaths]) async {
    final wanted = chapterPaths?.toSet();
    final rows = [
      for (final d in await db.downloadsDao.downloadsOf(novelId))
        if (wanted == null || wanted.contains(d.chapterPath)) d,
    ];
    for (final d in rows) {
      try {
        await File('${downloadsDir.path}/${d.filePath}').delete();
      } on FileSystemException {
        // Already gone.
      }
    }
    await db.downloadsDao.removeDownloads(novelId, rows.map((d) => d.chapterPath));
    await images.sweep();
    return rows.length;
  }

  /// Saves a chapter's text and, unless images are hidden, its images (kept as
  /// files, shared between chapters). [imagesNow]: wait for the images (a
  /// download); otherwise they are fetched in the background, so a chapter
  /// being read isn't held up.
  Future<void> saveChapter(String novelId, String chapterPath, String html, DownloadOrigin origin, {String? pluginId, bool imagesNow = false}) async {
    final name = '${novelId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '')}/${_safeName(chapterPath)}.html.gz';
    final file = File('${downloadsDir.path}/$name');
    await file.parent.create(recursive: true);
    final bytes = gzip.encode(utf8.encode(html));
    await file.writeAsBytes(bytes, flush: true);
    await db.downloadsDao.recordDownload(
        novelId: novelId, chapterPath: chapterPath, filePath: name, sizeBytes: bytes.length, origin: origin);
    final saving = _saveImages(novelId, chapterPath, html, pluginId);
    if (imagesNow) {
      await saving;
    } else {
      unawaited(saving);
    }
  }

  Future<void> _saveImages(String novelId, String chapterPath, String html, String? pluginId) async {
    try {
      final mode = ReaderSettings.fromJson(await db.settingsDao.getSetting(readerSettingsKey)).imageMode;
      if (mode == ImageMode.hide) return;
      final sources = imageSourcesOf(html);
      if (sources.isNotEmpty) await images.saveFor(novelId, chapterPath, sources, pluginId: pluginId);
    } on Object catch (e) {
      onLog?.call('Saving the images of $chapterPath failed: $e');
    }
  }

  static String _safeName(String path) {
    final digest = path.codeUnits.fold<int>(0x811c9dc5, (h, c) => ((h ^ c) * 0x01000193) & 0xffffffff);
    final tail = path.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-');
    return '${tail.length > 60 ? tail.substring(tail.length - 60) : tail}-${digest.toRadixString(16)}';
  }
}
