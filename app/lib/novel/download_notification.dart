import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/app_log.dart';
import '../core/widgets.dart' show describeError;
import '../router.dart' show novelLocation;
import '../core/keep_alive.dart';
import 'download_queue.dart';

/// Mirrors the download queue into the background keep-alive: running while
/// anything is queued, showing the novel being downloaded (one at a time);
/// tapping it opens that novel, Cancel cancels everything. When the app isn't
/// in the foreground, each finished novel also gets its own notification
/// (in the foreground a snackbar says so instead).
class DownloadNotification {
  DownloadNotification(this._queue, this._keepAlive, this._log, {bool Function()? inForeground})
      : _inForeground = inForeground ?? _appResumed {
    _queue.addListener(_update);
    _cancelSub = _keepAlive.cancelRequests.listen((_) => _queue.cancelAll());
    _finishedSub = _queue.events.listen(_finished);
  }

  static bool _appResumed() => WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  final bool Function() _inForeground;
  late final StreamSubscription<DownloadsFinished> _finishedSub;

  final DownloadQueue _queue;
  final BackgroundKeepAlive _keepAlive;
  final AppLog _log;
  late final StreamSubscription<void> _cancelSub;
  String? _shown; // last state sent, to skip duplicate updates

  void _update() {
    final all = _queue.allProgress;
    if (all.isEmpty) {
      if (_shown != null) {
        _shown = null;
        _keepAlive.stop().catchError(_failed);
      }
      return;
    }
    final current = all.where((p) => p.novel.id == _queue.currentNovel?.id).firstOrNull ?? all.first;
    final others = all.length - 1;
    final position = current.done + current.failed + 1 > current.total ? current.total : current.done + current.failed + 1;
    final title = 'Downloading ${current.novelName}';
    final text = [
      '$position of ${current.total}',
      if (current.failed > 0) '${current.failed} failed',
      if (others > 0) '$others more novel${others == 1 ? '' : 's'} queued',
    ].join(' · ');
    final state = '$title|$text';
    if (state == _shown) return;
    _shown = state;
    _keepAlive
        .show(
          title: title,
          text: text,
          done: current.done + current.failed,
          total: current.total,
          route: novelLocation(current.novel.pluginId, current.novel.path),
        )
        .catchError(_failed);
  }

  void _finished(DownloadsFinished f) {
    if (_inForeground()) return;
    final chapters = '${f.done} chapter${f.done == 1 ? '' : 's'}';
    _keepAlive
        .notifyFinished(
          // One per novel; above the progress notification's id.
          id: 2000 + (f.novelId.hashCode & 0xfffffff),
          title: f.novelName,
          text: f.stopReason != null
              ? 'Downloads stopped after repeated errors: ${describeError(f.stopReason!)}'
              : 'Downloaded $chapters${f.failed > 0 ? ', ${f.failed} failed' : ''}',
          route: novelLocation(f.novel.pluginId, f.novel.path),
        )
        .catchError(_failed);
  }

  void _failed(Object e) => _log.warn(LogSource.app, 'Download notification failed', details: e);

  void dispose() {
    _queue.removeListener(_update);
    _cancelSub.cancel();
    _finishedSub.cancel();
    if (_shown != null) _keepAlive.stop().catchError(_failed);
  }
}
