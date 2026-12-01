import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../router.dart';
import '../tts/tts_controller.dart';
import 'widgets.dart' show describeError;
import '../settings/app_settings.dart';
import 'login.dart';
import 'services.dart';

/// Reacts to what happens around the app, for the whole app:
/// - a plugin request hits a Cloudflare check: offers the in-app browser (the one
///   thing here that is asked of you, so it is on screen);
/// - a tapped notification: opens its screen (the media notification: the reader at what TTS
///   is reading);
/// - the app comes back to the front or the network returns: the automatic
///   library check, if due, and fresh connections.
///
/// What you asked for shows its result here (a snackbar): a download from the
/// novel screen, Update library, cancelling. What the app started itself
/// (automatic library check, automatic download) is only a notification
/// ([ActivityNotification]), so it never takes the screen from what you are reading.
class AppEventsListener extends ConsumerStatefulWidget {
  const AppEventsListener({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<AppEventsListener> createState() => _AppEventsListenerState();
}

class _AppEventsListenerState extends ConsumerState<AppEventsListener> {
  StreamSubscription<Object?>? _sub;
  StreamSubscription<Object?>? _downloadsSub;
  StreamSubscription<Object?>? _updateSub;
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
    _downloadsSub = ref.read(servicesProvider).downloads.events.listen((f) {
      if (!f.manual && !f.cancelled) return; // the app's own: a notification only
      final done = '${f.done} chapter${f.done == 1 ? '' : 's'}';
      final message = f.cancelled
          ? '${f.novelName}: downloads cancelled${f.done > 0 ? ' ($done downloaded)' : ''}'
          : f.stopReason != null
              ? '${f.novelName}: downloads stopped after repeated errors (${describeError(f.stopReason!)})'
              : '${f.novelName}: downloaded $done${f.failed > 0 ? ', ${f.failed} failed' : ''}';
      scaffoldMessengerKey.currentState?.showSnackBar(SnackBar(content: Text(message)));
    });
    _updateSub = ref.read(servicesProvider).updater.finished.listen((r) {
      if (!r.manual || r.cancelled) return; // the automatic check: a notification only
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
    _sub = ref.read(servicesProvider).challenges.listen((c) async {
      // While you read, a check that can't pass just fails; the prompt isn't worth interrupting the page.
      if (ref.read(routerProvider).state.uri.path.startsWith('/reader/')) return;
      if (DateTime.now().difference(_lastShown) < const Duration(seconds: 10)) return;
      _lastShown = DateTime.now();
      // Name the source: its site's address often isn't its name.
      final id = c.pluginId;
      final name = id == null ? null : (await ref.read(sourceSiteProvider(id).future))?.name;
      if (!mounted) return;
      scaffoldMessengerKey.currentState?.showSnackBar(SnackBar(
        content: Text(name == null ? '${c.url.host} wants a Cloudflare check' : '$name (${c.url.host}) wants a Cloudflare check'),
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
    _updateSub?.cancel();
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
    if (route == ttsLocation) {
      final tts = ref.read(ttsControllerProvider);
      final session = tts.session, chapter = tts.chapter;
      // TTS off: the app as it was.
      if (session == null || chapter == null) return;
      // A reader of that novel is already showing it, following TTS.
      if (router.state.uri.path == '/reader/${session.novel.id}') return;
      route = readerLocation(session.novel.id, session.chapters[chapter].chapter.path, atTts: true);
    }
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
