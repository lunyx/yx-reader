import 'dart:async';

import 'package:flutter/widgets.dart';

import '../library/library_updater.dart';
import '../novel/download_queue.dart';
import '../router.dart' show novelLocation, updatesLocation;
import 'app_log.dart';
import 'keep_alive.dart';
import 'widgets.dart' show describeError;

/// Mirrors background work into the keep-alive notification: a library
/// update ("Updating library · 12 of 40"), else the novel being downloaded
/// (one at a time). It keeps the app running while either has work. Tapping
/// opens the Updates tab or that novel; Cancel cancels everything. Finished
/// work also gets its own notification. Work the app started (the automatic
/// library check, automatic download) reports only through it, even with the app
/// open, so nothing lands over what you are reading. Work you started shows its
/// result on screen instead (see AppEventsListener), so it is notified only when
/// the app isn't in front.
class ActivityNotification {
  ActivityNotification(this._queue, this._updater, this._keepAlive, this._log, {bool Function()? inForeground}) : _inForeground = inForeground ?? _appResumed {
    _queue.addListener(_update);
    _updater?.addListener(_update);
    _cancelSub = _keepAlive.cancelRequests.listen((_) {
      _queue.cancelAll();
      _updater?.cancel();
    });
    _finishedSub = _queue.events.listen(_finished);
    _updateFinishedSub = _updater?.finished.listen(_updateFinished);
  }

  static bool _appResumed() => WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  final bool Function() _inForeground;
  late final StreamSubscription<DownloadsFinished> _finishedSub;
  late final StreamSubscription<LibraryUpdateResult>? _updateFinishedSub;

  final DownloadQueue _queue;
  final LibraryUpdater? _updater;
  final BackgroundKeepAlive _keepAlive;
  final AppLog _log;
  late final StreamSubscription<void> _cancelSub;
  String? _shown; // last state sent, to skip duplicate updates

  void _update() {
    final updater = _updater;
    if (updater != null && updater.running) {
      final queued = _queue.allProgress.fold<int>(0, (n, p) => n + p.remaining);
      final text = [
        '${updater.done + 1 > updater.total ? updater.total : updater.done + 1} of ${updater.total}',
        if (updater.newChapters > 0) '${updater.newChapters} new chapters',
        if (updater.failed > 0) '${updater.failed} failed',
        if (queued > 0) '$queued downloads queued',
      ].join(' · ');
      final state = 'update|$text';
      if (state == _shown) return;
      _shown = state;
      _keepAlive
          .show(title: 'Updating library', text: text, done: updater.done, total: updater.total, route: updatesLocation)
          .catchError(_failed);
      return;
    }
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
      if (_queue.waitingForNetwork) 'Waiting for connection',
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
    if (f.cancelled || (f.manual && _inForeground())) return;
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

  void _updateFinished(LibraryUpdateResult r) {
    if (r.newChapters == 0 || (r.manual && _inForeground())) return;
    _keepAlive
        .notifyFinished(
          id: 1999,
          title: 'Library updated',
          text: '${r.newChapters} new chapter${r.newChapters == 1 ? '' : 's'} in ${r.novelsWithNew} novel${r.novelsWithNew == 1 ? '' : 's'}',
          route: updatesLocation,
        )
        .catchError(_failed);
  }

  void _failed(Object e) => _log.warn(LogSource.app, 'Activity notification failed', details: e);

  void dispose() {
    _queue.removeListener(_update);
    _updater?.removeListener(_update);
    _cancelSub.cancel();
    _finishedSub.cancel();
    _updateFinishedSub?.cancel();
    if (_shown != null) _keepAlive.stop().catchError(_failed);
  }
}
