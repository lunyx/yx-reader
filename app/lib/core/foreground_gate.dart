import 'dart:async';

/// Lets background work (library updates, downloads) step aside for what the
/// user is doing.
///
/// Work the user is waiting for (opening a chapter or a novel, browsing,
/// searching) runs through [run]. Background work calls [whenIdle] before
/// each unit and waits while any of that is in progress, plus a short
/// [grace] after it ends, so back-to-back loads (a chapter and its
/// preloads) count as one stretch.
///
/// This is cooperative: it never interrupts a request already running, it
/// only keeps new background work from starting meanwhile.
class ForegroundGate {
  ForegroundGate({this.grace = const Duration(seconds: 1)});

  final Duration grace;
  var _active = 0;
  DateTime? _lastEnd;
  Completer<void>? _drained;

  bool get busy => _active > 0 || _remainingGrace > Duration.zero;

  Duration get _remainingGrace {
    final end = _lastEnd;
    if (end == null) return Duration.zero;
    final left = grace - DateTime.now().difference(end);
    return left > Duration.zero ? left : Duration.zero;
  }

  /// Runs user-facing [task], keeping background work waiting meanwhile.
  Future<T> run<T>(Future<T> Function() task) async {
    _active++;
    try {
      return await task();
    } finally {
      _active--;
      _lastEnd = DateTime.now();
      if (_active == 0) {
        _drained?.complete();
        _drained = null;
      }
    }
  }

  /// Completes when no user-facing work is running (or just ended). Timers
  /// exist only while someone is waiting here.
  Future<void> whenIdle() async {
    while (busy) {
      if (_active > 0) {
        await (_drained ??= Completer<void>()).future;
      } else {
        await Future<void>.delayed(_remainingGrace);
      }
    }
  }
}
