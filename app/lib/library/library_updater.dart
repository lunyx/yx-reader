import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:storage/storage.dart';

import '../core/app_log.dart';
import '../settings/app_settings.dart';

/// What a library update did.
class LibraryUpdateResult {
  const LibraryUpdateResult({
    required this.checked,
    required this.failed,
    required this.newChapters,
    required this.novelsWithNew,
    required this.cancelled,
  });
  final int checked, failed, newChapters, novelsWithNew;
  final bool cancelled;
}

typedef NovelRefresher = Future<({String id, int newChapters, List<String> newPaths})> Function(String pluginId, String path);

/// Called with a novel's new chapters when automatic download is on and the
/// novel is one you've started.
typedef NewChaptersHandler = Future<void> Function(NovelRow novel, List<String> paths);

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
    this.onNewChapters,
    DateTime Function()? now,
  })  : _refresh = refresh,
        _log = log,
        _now = now ?? DateTime.now;

  final AppDatabase db;
  final NovelRefresher _refresh;
  final AppLog _log;
  final int maxConsecutiveFailures;

  /// Downloads new chapters (the "download new chapters" setting).
  final NewChaptersHandler? onNewChapters;
  final DateTime Function() _now;

  static const lastRunKey = 'libraryUpdate.lastRun';

  final _finished = StreamController<LibraryUpdateResult>.broadcast();
  Stream<LibraryUpdateResult> get finished => _finished.stream;

  var _autoDownload = false;
  var _started = <String>{};
  var _running = false;
  var _cancelled = false;
  var _disposed = false;
  int total = 0, done = 0, failed = 0, newChapters = 0, _novelsWithNew = 0;
  String? currentName;

  bool get running => _running;

  /// Novels to check under [settings]: library novels, minus finished ones
  /// and ones not started, as configured.
  static List<NovelRow> select(List<LibraryNovel> library, UpdateSettings settings) => [
        for (final l in library)
          if (!(settings.skipCompleted && _finishedStatus(l.novel.status)) && !(settings.skipNotStarted && !l.started)) l.novel,
      ];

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
    final last = await lastRun();
    if (last != null && _now().difference(last) < settings.interval) return;
    await run(settings);
  }

  void cancel() {
    if (_running) _cancelled = true;
  }

  /// Checks the library. Does nothing if an update is already running.
  Future<LibraryUpdateResult?> run(UpdateSettings settings) async {
    if (_running) return null;
    _running = true;
    _cancelled = false;
    total = done = failed = newChapters = _novelsWithNew = 0;
    currentName = null;
    final library = await db.libraryDao.watchLibrary().first;
    final novels = select(library, settings);
    _autoDownload = settings.autoDownload;
    _started = {for (final l in library) if (l.started) l.novel.id};
    total = novels.length;
    notifyListeners();
    _log.info(LogSource.app, 'Library update: checking ${novels.length} novels');

    final bySource = <String, List<NovelRow>>{};
    for (final n in novels) {
      bySource.putIfAbsent(n.pluginId, () => []).add(n);
    }
    await Future.wait([for (final group in bySource.values) _runSource(group)]);

    final result = LibraryUpdateResult(
        checked: done, failed: failed, newChapters: newChapters, novelsWithNew: _novelsWithNew, cancelled: _cancelled);
    _running = false;
    currentName = null;
    if (!_disposed) {
      await db.settingsDao.setSetting(lastRunKey, _now().millisecondsSinceEpoch);
      _log.info(LogSource.app,
          'Library update ${result.cancelled ? 'cancelled' : 'finished'}: ${result.checked} checked, ${result.failed} failed, '
          '${result.newChapters} new chapters in ${result.novelsWithNew} novels');
      _finished.add(result);
      notifyListeners();
    }
    return result;
  }

  Future<void> _runSource(List<NovelRow> novels) async {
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
        // Novels you've started: their new chapters are downloaded right away.
        if (_autoDownload && r.newPaths.isNotEmpty && _started.contains(novel.id)) {
          try {
            await onNewChapters?.call(novel, r.newPaths);
          } catch (e) {
            _log.warn(LogSource.app, 'Queueing new chapters of ${novel.name} for download failed', details: e);
          }
        }
        _log.debug(LogSource.app, 'Checked ${novel.name}: ${r.newChapters} new');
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
