import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:storage/storage.dart';

import '../core/app_log.dart';

/// Download progress for one novel.
class NovelDownloadProgress {
  NovelDownloadProgress(this.novel);
  final NovelRow novel;
  String get novelName => novel.customName ?? novel.name;
  int total = 0;
  int done = 0;
  int failed = 0;
  int get remaining => total - done - failed;
}

/// A novel's queued downloads finished, or stopped after repeated failures.
class DownloadsFinished {
  const DownloadsFinished({required this.novel, required this.done, required this.failed, this.stopReason, this.cancelled = false, this.manual = false});
  final NovelRow novel;
  String get novelId => novel.id;
  String get novelName => novel.customName ?? novel.name;
  final int done;
  final int failed;

  /// Set when the remaining chapters were dropped because downloads kept failing.
  final Object? stopReason;

  /// Stopped by the user.
  final bool cancelled;

  /// Started by the user (a download from the novel screen), not by the app (automatic download of new chapters).
  final bool manual;
}

enum ChapterDownloadStatus { none, queued, downloading }

typedef ChapterDownloader = Future<bool> Function(NovelRow novel, String chapterPath);

/// In-memory queue of chapter downloads (not persisted: lost on restart).
///
/// One chapter at a time, so sources aren't hammered. Jobs are idempotent:
/// chapters already queued are skipped, and the downloader skips chapters
/// already on disk. After [maxConsecutiveFailures] failures in a row for a
/// novel (site down, Cloudflare check, offline), its remaining chapters are
/// dropped instead of failing one by one.
class DownloadQueue extends ChangeNotifier {
  DownloadQueue({
    required ChapterDownloader download,
    required AppLog log,
    this.maxConsecutiveFailures = 3,
    this.chapterTimeout = const Duration(minutes: 2),
    bool Function()? isOnline,
    Stream<bool>? onlineChanges,
  })  : _download = download,
        _log = log,
        _isOnline = isOnline ?? (() => true) {
    // No timers: waiting for the network is waiting for this event.
    _onlineSub = onlineChanges?.listen((online) {
      if (online) _wake();
    });
  }

  final ChapterDownloader _download;
  final bool Function() _isOnline;
  StreamSubscription<bool>? _onlineSub;
  Completer<void>? _onlineWaiter;
  final AppLog _log;
  final int maxConsecutiveFailures;

  /// Backstop so one chapter that never finishes (e.g. a plugin promise that
  /// never settles) can't block the queue; it counts as a failure.
  final Duration chapterTimeout;

  final _pending = Queue<(NovelRow, String)>();
  final _queued = <String, Set<String>>{}; // novel id -> pending paths
  final _progress = <String, NovelDownloadProgress>{};
  final _failStreak = <String, int>{};
  final _events = StreamController<DownloadsFinished>.broadcast();
  (String, String)? _current; // (novel id, path)
  NovelRow? _currentNovel;
  var _running = false;
  var _disposed = false;

  Stream<DownloadsFinished> get events => _events.stream;

  /// Downloads are paused until the device has a network again (airplane mode,
  /// no signal). Queued chapters stay queued and nothing counts as failed.
  bool waitingForNetwork = false;

  void _wake() {
    final w = _onlineWaiter;
    _onlineWaiter = null;
    if (w != null && !w.isCompleted) w.complete();
  }

  NovelDownloadProgress? progressOf(String novelId) => _progress[novelId];

  /// The novel being downloaded now (or last, between chapters).
  NovelRow? get currentNovel => _currentNovel;

  /// Progress of every novel with queued downloads.
  List<NovelDownloadProgress> get allProgress => _progress.values.toList();

  ChapterDownloadStatus statusOf(String novelId, String chapterPath) {
    if (_current == (novelId, chapterPath)) return ChapterDownloadStatus.downloading;
    return (_queued[novelId]?.contains(chapterPath) ?? false) ? ChapterDownloadStatus.queued : ChapterDownloadStatus.none;
  }

  /// Queues [chapterPaths] (in order) for download. Returns how many were added.
  /// [manual]: the user asked for it, so how it ends is shown on screen; otherwise
  /// (automatic download) only in a notification.
  int enqueue(NovelRow novel, Iterable<String> chapterPaths, {bool manual = false}) {
    if (manual) _manual.add(novel.id);
    final queued = _queued.putIfAbsent(novel.id, () => {});
    var added = 0;
    for (final path in chapterPaths) {
      if (_current == (novel.id, path) || !queued.add(path)) continue;
      _pending.add((novel, path));
      added++;
    }
    if (queued.isEmpty) _queued.remove(novel.id);
    if (added == 0) return 0;
    (_progress[novel.id] ??= NovelDownloadProgress(novel)).total += added;
    _log.info(LogSource.app, 'Queued $added chapter downloads for ${novel.name}');
    notifyListeners();
    unawaited(_run());
    return added;
  }

  /// Drops a novel's queued chapters (the one in progress still finishes).
  void cancel(String novelId) {
    final dropped = _queued.remove(novelId)?.length ?? 0;
    if (dropped == 0) return;
    _pending.removeWhere((j) => j.$1.id == novelId);
    final p = _progress[novelId];
    if (p != null) p.total -= dropped;
    _log.info(LogSource.app, 'Cancelled $dropped queued chapter downloads');
    _cancelled.add(novelId);
    if (_current?.$1 != novelId) _finish(novelId);
    if (_pending.isEmpty) _wake(); // a paused loop ends
    notifyListeners();
  }

  /// Drops every novel's queued chapters.
  void cancelAll() {
    for (final id in _queued.keys.toList()) {
      cancel(id);
    }
  }

  Future<void> _run() async {
    if (_running) return;
    _running = true;
    try {
      while (_pending.isNotEmpty && !_disposed) {
        if (!_isOnline()) {
          waitingForNetwork = true;
          notifyListeners();
          _log.info(LogSource.app, 'Downloads paused: no network');
          await (_onlineWaiter ??= Completer<void>()).future;
          waitingForNetwork = false;
          if (_disposed) return;
          _log.info(LogSource.app, 'Downloads resuming');
          notifyListeners();
          continue;
        }
        final (novel, path) = _pending.removeFirst();
        _queued[novel.id]?.remove(path);
        _current = (novel.id, path);
        _currentNovel = novel;
        notifyListeners();
        Object? error;
        try {
          final watch = Stopwatch()..start();
          final fetched = await _download(novel, path).timeout(chapterTimeout,
              onTimeout: () => throw TimeoutException('Chapter download took over ${chapterTimeout.inSeconds} s'));
          _log.debug(LogSource.app,
              fetched ? 'Downloaded $path in ${watch.elapsedMilliseconds} ms' : 'Already downloaded: $path');
          _failStreak.remove(novel.id);
        } catch (e) {
          error = e;
          _log.warn(LogSource.app, 'Downloading $path (${novel.name}) failed', details: e);
        }
        if (_disposed) return;
        _current = null;
        if (error != null && !_isOnline() && _cancelled.contains(novel.id) && !(_queued[novel.id]?.isNotEmpty ?? false)) {
          // Cancelled while this chapter was downloading: the network dropping doesn't bring it back.
          _finish(novel.id);
          notifyListeners();
          continue;
        }
        if (error != null && !_isOnline()) {
          // The network went away mid-chapter: not a failure of the chapter or the site. Back to the front.
          _pending.addFirst((novel, path));
          _queued.putIfAbsent(novel.id, () => {}).add(path);
          notifyListeners();
          continue;
        }
        final p = _progress[novel.id]!;
        if (error == null) {
          p.done++;
        } else {
          p.failed++;
          final streak = _failStreak[novel.id] = (_failStreak[novel.id] ?? 0) + 1;
          if (streak >= maxConsecutiveFailures && (_queued[novel.id]?.isNotEmpty ?? false)) {
            final dropped = _queued.remove(novel.id)!.length;
            _pending.removeWhere((j) => j.$1.id == novel.id);
            p.total -= dropped;
            _log.warn(LogSource.app, 'Stopped downloads for ${novel.name} after $streak failures in a row; dropped $dropped');
            _finish(novel.id, stopReason: error);
            notifyListeners();
            continue;
          }
        }
        if (_queued[novel.id]?.isEmpty ?? true) _finish(novel.id, stopReason: null);
        notifyListeners();
      }
    } finally {
      _running = false;
    }
  }

  final _cancelled = <String>{};
  final _manual = <String>{};

  void _finish(String novelId, {Object? stopReason}) {
    final cancelled = _cancelled.remove(novelId);
    final manual = _manual.remove(novelId);
    _queued.remove(novelId);
    _failStreak.remove(novelId);
    final p = _progress.remove(novelId);
    if (p == null) return;
    _log.info(LogSource.app, 'Downloads for ${p.novelName}: ${p.done} done, ${p.failed} failed');
    _events.add(DownloadsFinished(novel: p.novel, done: p.done, failed: p.failed, stopReason: stopReason, cancelled: cancelled, manual: manual));
  }

  @override
  void dispose() {
    _disposed = true;
    _onlineSub?.cancel();
    _wake();
    _pending.clear();
    _events.close();
    super.dispose();
  }
}
