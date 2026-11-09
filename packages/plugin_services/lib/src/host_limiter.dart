import 'dart:async';
import 'dart:collection';

/// Limits concurrent requests globally and per host, with an optional
/// minimum gap between request starts to the same host. Polite to sources and
/// keeps library updates and global search from flooding the network.
class HostLimiter {
  HostLimiter({this.maxConcurrent = 8, this.maxPerHost = 2, this.minGapPerHost = Duration.zero});

  final int maxConcurrent;
  final int maxPerHost;
  final Duration minGapPerHost;

  var _active = 0;
  final _activePerHost = <String, int>{};
  final _lastStart = <String, DateTime>{};
  final _waiting = Queue<_Waiter>();

  /// Runs [task] when a slot for [host] is free.
  Future<T> run<T>(String host, Future<T> Function() task) async {
    await _acquire(host);
    try {
      return await task();
    } finally {
      _release(host);
    }
  }

  Future<void> _acquire(String host) {
    if (_canStart(host)) {
      _start(host);
      return _gap(host);
    }
    final w = _Waiter(host);
    _waiting.add(w);
    return w.completer.future.then((_) => _gap(host));
  }

  bool _canStart(String host) => _active < maxConcurrent && (_activePerHost[host] ?? 0) < maxPerHost;

  void _start(String host) {
    _active++;
    _activePerHost[host] = (_activePerHost[host] ?? 0) + 1;
  }

  Future<void> _gap(String host) async {
    if (minGapPerHost == Duration.zero) return;
    final last = _lastStart[host];
    final now = DateTime.now();
    final next = last == null ? now : last.add(minGapPerHost);
    _lastStart[host] = next.isAfter(now) ? next : now;
    if (next.isAfter(now)) await Future<void>.delayed(next.difference(now));
  }

  void _release(String host) {
    _active--;
    final n = (_activePerHost[host] ?? 1) - 1;
    n == 0 ? _activePerHost.remove(host) : _activePerHost[host] = n;
    // Start the first waiters (in order) that now fit.
    for (final w in _waiting.toList()) {
      if (!_canStart(w.host)) continue;
      _waiting.remove(w);
      _start(w.host);
      w.completer.complete();
    }
  }
}

class _Waiter {
  _Waiter(this.host);
  final String host;
  final completer = Completer<void>();
}
