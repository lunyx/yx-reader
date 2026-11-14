import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../router.dart';
import '../settings/app_settings.dart';
import 'services.dart';
import 'widgets.dart';

/// App-wide notices: offers the in-app browser when a plugin request hits a
/// Cloudflare challenge, reports finished chapter downloads, and opens the
/// screen of a tapped notification.
class ChallengeListener extends ConsumerStatefulWidget {
  const ChallengeListener({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<ChallengeListener> createState() => _ChallengeListenerState();
}

class _ChallengeListenerState extends ConsumerState<ChallengeListener> {
  StreamSubscription<Object?>? _sub;
  StreamSubscription<Object?>? _downloadsSub;
  StreamSubscription<Object?>? _openSub;
  StreamSubscription<Object?>? _updateSub;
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
    // A finished batch needs no toast: the novel's progress bar goes away, and the notification covers
    // the background. Only a batch that went wrong says so, since nothing else would.
    _downloadsSub = ref.read(servicesProvider).downloads.events.listen((f) {
      if (f.stopReason == null && f.failed == 0) return;
      final message = f.stopReason != null
          ? '${f.novelName}: downloads stopped after repeated errors (${describeError(f.stopReason!)})'
          : '${f.novelName}: downloaded ${f.done} chapter${f.done == 1 ? '' : 's'}, ${f.failed} failed';
      scaffoldMessengerKey.currentState?.showSnackBar(SnackBar(content: Text(message)));
    });
    _updateSub = ref.read(servicesProvider).updater.finished.listen((r) {
      if (r.cancelled) return;
      final skipped = r.notInstalled > 0 ? '${r.notInstalled} skipped, source not installed' : null;
      final String message;
      if (r.offline) {
        message = "You're offline: the library was not checked";
      } else if (r.checked == 0 && r.failed == 0) {
        message = skipped == null ? 'No novels to check' : 'Nothing checked: ${r.notInstalled} novel${r.notInstalled == 1 ? '' : 's'} skipped, source not installed';
      } else if (r.newChapters == 0) {
        message = '${r.failed == 0 ? 'Library is up to date' : 'No new chapters found, ${r.failed} could not be checked'}${skipped == null ? '' : ' · $skipped'}';
      } else {
        message = 'Library updated: ${r.newChapters} new chapter${r.newChapters == 1 ? '' : 's'} in '
            '${r.novelsWithNew} novel${r.novelsWithNew == 1 ? '' : 's'}${r.failed > 0 ? ', ${r.failed} failed' : ''}${skipped == null ? '' : ' · $skipped'}';
      }
      final onUpdates = ref.read(routerProvider).state.uri.path == updatesLocation;
      scaffoldMessengerKey.currentState?.showSnackBar(SnackBar(
        content: Text(message),
        action: r.newChapters > 0 && !onUpdates
            ? SnackBarAction(label: 'View', onPressed: () => ref.read(routerProvider).go(updatesLocation))
            : null,
      ));
    });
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
    _downloadsSub?.cancel();
    _openSub?.cancel();
    _updateSub?.cancel();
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
