import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Whether the device has any network at all (not whether the internet works:
/// a captive portal or a dead Wi-Fi still counts as a network). Offline means
/// the system says there is none, e.g. airplane mode. Event-driven: nothing
/// here polls or runs timers, so being offline costs no CPU.
abstract class NetworkStatus {
  bool get online;

  /// On mobile data only (no Wi-Fi or Ethernet): big downloads wait for
  /// another connection. False when unknown.
  bool get metered;

  /// Emits when [online] changes.
  Stream<bool> get changes;

  void dispose();
}

/// A status set by hand (tests, platforms without a connectivity plugin).
class ManualNetworkStatus implements NetworkStatus {
  ManualNetworkStatus({bool online = true, this.metered = false}) : _online = online;
  bool _online;

  @override
  bool metered;
  final _changes = StreamController<bool>.broadcast();

  @override
  bool get online => _online;

  set online(bool value) {
    if (value == _online) return;
    _online = value;
    _changes.add(value);
  }

  @override
  Stream<bool> get changes => _changes.stream;

  @override
  void dispose() => _changes.close();
}

/// The system's view, through connectivity_plus. Anything unexpected (no
/// plugin, an error) counts as online: never block work on a guess.
class PlatformNetworkStatus implements NetworkStatus {
  PlatformNetworkStatus() {
    _start();
  }

  final _connectivity = Connectivity();
  final _changes = StreamController<bool>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _sub;
  var _online = true;
  var _metered = false;

  @override
  bool get metered => _metered;

  Future<void> _start() async {
    try {
      _apply(await _connectivity.checkConnectivity());
      _sub = _connectivity.onConnectivityChanged.listen(_apply, onError: (Object _) {});
    } catch (_) {
      // No connectivity support here: stay online.
    }
  }

  void _apply(List<ConnectivityResult> results) {
    final online = !(results.isNotEmpty && results.every((r) => r == ConnectivityResult.none));
    _metered = results.contains(ConnectivityResult.mobile) &&
        !results.any((r) => r == ConnectivityResult.wifi || r == ConnectivityResult.ethernet);
    if (online == _online) return;
    _online = online;
    if (!_changes.isClosed) _changes.add(online);
  }

  @override
  bool get online => _online;

  @override
  Stream<bool> get changes => _changes.stream;

  @override
  void dispose() {
    _sub?.cancel();
    _changes.close();
  }
}
