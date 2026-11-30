import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:storage/storage.dart';

import '../core/app_log.dart';
import '../book_folders/book_folder_source.dart' show isBookFolder;
import '../settings/app_settings.dart';
import '../sources/plugin_manager.dart' show SourceNotInstalled;

/// What a library update did.
class LibraryUpdateResult {
  const LibraryUpdateResult({
    required this.checked,
    required this.failed,
    required this.newChapters,
    required this.novelsWithNew,
    required this.cancelled,
    this.notInstalled = 0,
    this.skipped = 0,
    this.offline = false,
    this.manual = false,
  });
  final int checked, failed, newChapters, novelsWithNew;

  /// Novels left out because their source isn't installed (not failures).
  final int notInstalled;

  /// Novels left out quietly this time (a server book folder that can't be reached), not failures.
  final int skipped;

  /// Nothing was checked: the device has no network.
  final bool offline;
  final bool cancelled;

  /// The user asked for this check (Update library, pull to refresh), not the automatic one.
  final bool manual;
}

typedef NovelRefresher = Future<({String id, int newChapters, List<String> newPaths})> Function(String pluginId, String path);

/// Checks library novels for new chapters (the Updates tab).
///
/// Each source gets one chain of requests, one novel after another, so no
/// site is hit in parallel; different sources run side by side. After
/// [maxConsecutiveFailures] failures in a row, a source's remaining novels
/// are skipped (site down, a Cloudflare check, offline).
class LibraryUpdater extends ChangeNotifier {
  LibraryUpdater({
    required this.db,
    required NovelRefresher refresh,
    required AppLog log,
    this.maxConsecutiveFailures = 3,
    this.prepareSource,
    this.skipSource,
    bool Function()? isOnline,
    DateTime Function()? now,
  })  : _isOnline = isOnline ?? (() => true),
        _refresh = refresh,
        _log = log,
        _now = now ?? DateTime.now;

  final AppDatabase db;

  /// Called once per source, before its novels are checked (e.g. to renew its login). Failures don't stop the check.
  final Future<void> Function(String pluginId)? prepareSource;

  /// Asked once per source before its novels are checked: a reason to leave
  /// them out quietly this time (a server book folder that can't be reached,
  /// or mobile data), or null to check them. Left-out novels are not
  /// failures, aren't counted, and are checked again at the next update.
  final Future<String?> Function(String pluginId)? skipSource;
  final bool Function() _isOnline;
  final NovelRefresher _refresh;
  final AppLog _log;
  final int maxConsecutiveFailures;

  final DateTime Function() _now;

  static const lastRunKey = 'libraryUpdate.lastRun';

  final _finished = StreamController<LibraryUpdateResult>.broadcast();
  Stream<LibraryUpdateResult> get finished => _finished.stream;

  var _running = false;
  var _cancelled = false;
  var _disposed = false;
  int total = 0, done = 0, failed = 0, newChapters = 0, _novelsWithNew = 0, _notInstalled = 0, _skipped = 0;
  String? currentName;

  bool get running => _running;

  /// Novels to check under [settings]: library novels, minus the ones the
  /// skip rules leave out.
  static List<NovelRow> select(List<LibraryNovel> library, UpdateSettings settings) => [
        for (final l in library)
          if (shouldCheck(l.novel, started: l.started, excluded: l.inExcludedCategory, settings: settings)) l.novel,
      ];

  /// The skip rules, for one novel: finished novels (if [UpdateSettings.skipCompleted]),
  /// novels you haven't started (if [UpdateSettings.skipNotStarted]) and novels in a
  /// category that is left out of updates ([excluded]) are left out.
  static bool shouldCheck(NovelRow novel, {required bool started, bool excluded = false, required UpdateSettings settings}) =>
      !excluded && !(settings.skipCompleted && _finishedStatus(novel.status)) && !(settings.skipNotStarted && !started);

  /// Whether opening a library novel should refresh its chapter list in the
  /// background: automatic checks are on, the skip rules allow it, and the
  /// list is older than the automatic interval (or was never fetched).
  /// Manual refreshes don't ask: they always fetch.
  static bool dueOnOpen({
    required NovelRow novel,
    required bool started,
    bool excluded = false,
    required DateTime? fetchedAt,
    required DateTime now,
    required UpdateSettings settings,
  }) =>
      settings.automatic &&
      novel.inLibrary &&
      shouldCheck(novel, started: started, excluded: excluded, settings: settings) &&
      (fetchedAt == null || now.difference(fetchedAt) >= settings.interval);

  static bool _finishedStatus(String status) {
    final s = status.toLowerCase();
    return s == 'completed' || s == 'publishing finished' || s == 'cancelled';
  }

  Future<DateTime?> lastRun() async {
    final v = await db.settingsDao.getSetting(lastRunKey);
    return v is int ? DateTime.fromMillisecondsSinceEpoch(v) : null;
  }

  /// The automatic check: runs if enabled and the last check is older than
  /// [UpdateSettings.interval] (or there was none). Called when the app
  /// starts and when it comes back to the front.
  Future<void> runIfDue(UpdateSettings settings) async {
    if (!settings.automatic || _running) return;
    if (!_isOnline() && !await _hasBookFolderNovels()) return; // offline: run when the network is back (device book folders need none)
    final last = await lastRun();
    if (last != null && _now().difference(last) < settings.interval) return;
    await run(settings);
  }

  Future<bool> _hasBookFolderNovels() async => (await db.libraryDao.watchLibrary().first).any((n) => isBookFolder(n.novel.pluginId));

  void cancel() {
    if (_running) _cancelled = true;
  }

  /// Checks the library. Does nothing if an update is already running.
  /// [manual]: the user asked for it, so its result is shown on screen; the
  /// automatic check only notifies.
  Future<LibraryUpdateResult?> run(UpdateSettings settings, {bool manual = false}) async {
    if (_running) return null;
    final offline = !_isOnline();
    if (offline && !await _hasBookFolderNovels()) {
      // Nothing to try (airplane mode): say so, and don't count it as a check.
      _log.info(LogSource.app, 'Library update skipped: no network');
      final r = LibraryUpdateResult(checked: 0, failed: 0, newChapters: 0, novelsWithNew: 0, cancelled: false, offline: true, manual: manual);
      if (!_disposed) _finished.add(r);
      return r;
    }
    _running = true;
    final LibraryUpdateResult result;
    try {
      _cancelled = false;
      total = done = failed = newChapters = _novelsWithNew = _notInstalled = _skipped = 0;
      currentName = null;
      final installed = {for (final p in await db.sourcesDao.watchInstalledPlugins().first) p.pluginId};
      // Offline, only book folders can be checked (a device folder needs no network; server folders are left out by skipSource).
      final candidates = [for (final n in select(await db.libraryDao.watchLibrary().first, settings)) if (!offline || isBookFolder(n.pluginId)) n];
      // A novel whose source isn't installed (uninstalled, or gone from its repository)
      // can't be checked; that isn't a failure of the source, so it isn't attempted or counted as one.
      final novels = [for (final n in candidates) if (installed.contains(n.pluginId)) n];
      _notInstalled = candidates.length - novels.length;
      total = novels.length;
      notifyListeners();
      _log.info(LogSource.app,
          'Library update: checking ${novels.length} novels${_notInstalled > 0 ? ' ($_notInstalled skipped: source not installed)' : ''}');

      final bySource = <String, List<NovelRow>>{};
      for (final n in novels) {
        bySource.putIfAbsent(n.pluginId, () => []).add(n);
      }
      await Future.wait([for (final group in bySource.values) _runSource(group)]);

      result = LibraryUpdateResult(
          checked: done, failed: failed, newChapters: newChapters, novelsWithNew: _novelsWithNew, cancelled: _cancelled, notInstalled: _notInstalled, skipped: _skipped, manual: manual);
    } finally {
      // A throw (a database read, say) must not leave updates blocked until the app restarts.
      _running = false;
      currentName = null;
    }
    if (!_disposed) {
      // A check where every attempt failed (no usable network) isn't a check: the next one stays due.
      final allFailed = result.failed > 0 && result.failed >= result.checked;
      // An offline run only looked at book folder novels: the online ones are still due.
      if (!allFailed && !offline) await db.settingsDao.setSetting(lastRunKey, _now().millisecondsSinceEpoch);
      _log.info(LogSource.app,
          'Library update ${result.cancelled ? 'cancelled' : 'finished'}: ${result.checked} checked, ${result.failed} failed, '
          '${result.newChapters} new chapters in ${result.novelsWithNew} novels');
      _finished.add(result);
      notifyListeners();
    }
    return result;
  }

  Future<void> _runSource(List<NovelRow> novels) async {
    final skip = skipSource;
    if (skip != null && novels.isNotEmpty) {
      String? reason;
      try {
        reason = await skip(novels.first.pluginId);
      } on Object catch (e) {
        _log.warn(LogSource.app, 'Checking whether ${novels.first.pluginId} can be updated failed', details: e);
      }
      if (reason != null) {
        total -= novels.length;
        _skipped += novels.length;
        _log.info(LogSource.app, 'Library update: left out ${novels.length} novel${novels.length == 1 ? '' : 's'} from ${novels.first.pluginId}: $reason');
        notifyListeners();
        return;
      }
    }
    final prepare = prepareSource;
    if (prepare != null && novels.isNotEmpty && !_cancelled) {
      final pluginId = novels.first.pluginId;
      try {
        await prepare(pluginId);
      } on Object catch (e) {
        _log.warn(LogSource.app, 'Getting $pluginId ready for the check failed', details: e);
      }
    }
    var streak = 0;
    for (var i = 0; i < novels.length; i++) {
      if (_cancelled || _disposed) return;
      final novel = novels[i];
      currentName = novel.customName ?? novel.name;
      notifyListeners();
      try {
        final r = await _refresh(novel.pluginId, novel.path);
        streak = 0;
        newChapters += r.newChapters;
        if (r.newChapters > 0) _novelsWithNew++;
        _log.debug(LogSource.app, 'Checked ${novel.name}: ${r.newChapters} new');
      } on SourceNotInstalled {
        // Uninstalled while the update ran: not a failure of the source.
        _notInstalled++;
      } catch (e) {
        failed++;
        streak++;
        _log.warn(LogSource.app, 'Checking ${novel.name} failed', details: e);
        if (streak >= maxConsecutiveFailures && i < novels.length - 1) {
          final skipped = novels.length - 1 - i;
          total -= skipped;
          _log.warn(LogSource.app, 'Skipping $skipped more novels from ${novel.pluginId} after $streak failures in a row');
          done++;
          notifyListeners();
          return;
        }
      }
      done++;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _finished.close();
    super.dispose();
  }
}
