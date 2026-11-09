import 'dart:async';

import '../core/app_log.dart';
import '../core/keep_alive.dart';
import 'download_queue.dart';

/// Mirrors the download queue into the background keep-alive: running while
/// anything is queued, with overall progress; Cancel there cancels everything.
class DownloadNotification {
  DownloadNotification(this._queue, this._keepAlive, this._log) {
    _queue.addListener(_update);
    _cancelSub = _keepAlive.cancelRequests.listen((_) => _queue.cancelAll());
  }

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
    final total = all.fold<int>(0, (n, p) => n + p.total);
    final finished = all.fold<int>(0, (n, p) => n + p.done + p.failed);
    final failed = all.fold<int>(0, (n, p) => n + p.failed);
    final title = all.length == 1 ? 'Downloading ${all.first.novelName}' : 'Downloading ${all.length} novels';
    final text = '${finished + 1 > total ? total : finished + 1} of $total${failed > 0 ? ' · $failed failed' : ''}';
    final state = '$title|$text';
    if (state == _shown) return;
    _shown = state;
    _keepAlive.show(title: title, text: text, done: finished, total: total).catchError(_failed);
  }

  void _failed(Object e) => _log.warn(LogSource.app, 'Download notification failed', details: e);

  void dispose() {
    _queue.removeListener(_update);
    _cancelSub.cancel();
    if (_shown != null) _keepAlive.stop().catchError(_failed);
  }
}
