import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../router.dart';
import '../settings/app_settings.dart';
import 'services.dart';

/// Reacts to what happens around the app, for the whole app:
/// - a plugin request hits a Cloudflare check: offers the in-app browser (the one
///   thing here that is asked of you, so it is on screen);
/// - a tapped notification: opens its screen;
/// - the app comes back to the front or the network returns: the automatic
///   library check, if due, and fresh connections.
///
/// Results of background work (finished downloads, library updates) are not
/// shown here: they are notifications ([ActivityNotification]), so they never
/// take the screen from what you are reading.
class AppEventsListener extends ConsumerStatefulWidget {
  const AppEventsListener({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<AppEventsListener> createState() => _AppEventsListenerState();
}

class _AppEventsListenerState extends ConsumerState<AppEventsListener> {
  StreamSubscription<Object?>? _sub;
  StreamSubscription<Object?>? _openSub;
  StreamSubscription<bool>? _networkSub;
  Timer? _launchUpdate;
  late final AppLifecycleListener _lifecycle;
  DateTime _lastShown = DateTime(0);

  @override
  void initState() {
    super.initState();
    // Pooled connections may have died while the app was suspended.
    _lifecycle = AppLifecycleListener(onResume: () {
      ref.read(servicesProvider).http.resetConnections();
      _scheduleAutoUpdate(const Duration(seconds: 3));
    });
    // Tapped notifications open their screen (e.g. the novel being downloaded).
    final keepAlive = ref.read(servicesProvider).keepAlive;
    _openSub = keepAlive.openRequests.listen(_openRoute);
    keepAlive.takePendingRoute().then((r) => r == null ? null : _openRoute(r), onError: (_) => null);
    // The automatic check (if enabled and due): a moment after start, so the
    // first screen isn't competing, and when the app comes back to the front.
    _scheduleAutoUpdate(const Duration(seconds: 8));
    // The network came back (airplane mode off): the automatic check, if it is due.
    _networkSub = ref.read(servicesProvider).network.changes.listen((online) {
      if (online) _scheduleAutoUpdate(const Duration(seconds: 5));
    });
    _sub = ref.read(servicesProvider).challenges.listen((c) {
      if (DateTime.now().difference(_lastShown) < const Duration(seconds: 10)) return;
      _lastShown = DateTime.now();
      scaffoldMessengerKey.currentState?.showSnackBar(SnackBar(
        content: Text('${c.url.host} wants a Cloudflare check'),
        duration: const Duration(seconds: 8),
        action: SnackBarAction(
          label: 'Open',
          onPressed: () => ref.read(routerProvider).push(webViewLocation(c.url.origin, pluginId: c.pluginId)),
        ),
      ));
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _sub?.cancel();
    _openSub?.cancel();
    _networkSub?.cancel();
    _launchUpdate?.cancel();
    super.dispose();
  }

  /// Opens a notification's screen with a fresh, logical back stack:
  /// Library, then the screen. What was open before is discarded, as Android
  /// apps do for notifications, so Back goes to the Library (and then leaves
  /// the app) rather than to an unrelated screen.
  void _scheduleAutoUpdate(Duration delay) {
    if (_launchUpdate?.isActive ?? false) return;
    _launchUpdate = Timer(delay, () async {
      if (!mounted) return;
      final services = ref.read(servicesProvider);
      final settings = await services.db.settingsDao.getSetting(updateSettingsKey);
      await services.updater.runIfDue(UpdateSettings.fromJson(settings));
    });
  }

  void _openRoute(String route) {
    if (!mounted) return;
    final router = ref.read(routerProvider);
    // Already there (e.g. tapped while on that novel's page): leave it be.
    if (router.state.uri.toString() == route) return;
    // A tab (Updates) is shown as it is; other screens open over the Library.
    if (route == updatesLocation) return router.go(route);
    router.go('/library');
    router.push(route);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
