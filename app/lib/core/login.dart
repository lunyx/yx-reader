import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:plugin_services/plugin_services.dart';
import 'package:storage/storage.dart';

import '../router.dart';
import 'keep_alive.dart';
import 'services.dart';

/// A source's login (none, good, run out), kept up to date as logins are saved.
final loginStatusProvider = FutureProvider.autoDispose.family<LoginStatus, String>((ref, pluginId) {
  final sessions = ref.watch(servicesProvider).sessions;
  final sub = sessions.changes.where((id) => id == pluginId).listen((_) => ref.invalidateSelf());
  ref.onDispose(sub.cancel);
  return sessions.statusOf(pluginId);
});

/// The name and site of an installed source.
final sourceSiteProvider = FutureProvider.autoDispose.family<({String name, String? site})?, String>((ref, pluginId) async {
  final row = (await ref.watch(servicesProvider).db.sourcesDao.watchInstalledPlugins().first).where((p) => p.pluginId == pluginId).firstOrNull;
  return row == null ? null : (name: row.name, site: row.site);
});

/// Tells you, once per expiry, that a source's login ran out and could not be
/// renewed: a notification, never a message over the screen. Tapping it opens
/// the source's site in the in-app browser to log in again.
class LoginNotifier {
  LoginNotifier({required this.db, required this.sessions, required this.keepAlive});

  final AppDatabase db;
  final SessionStore sessions;
  final BackgroundKeepAlive keepAlive;

  static const settingKey = 'loginNotified';

  Future<void> expired(String pluginId) async {
    final status = await sessions.statusOf(pluginId);
    final until = status.until;
    if (!status.expired || until == null) return;
    final raw = await db.settingsDao.getSetting(settingKey);
    final told = <String, Object?>{if (raw is Map) ...raw.cast<String, Object?>()};
    if (told[pluginId] == until.millisecondsSinceEpoch) return; // already said for this login
    final plugin = (await db.sourcesDao.watchInstalledPlugins().first).where((p) => p.pluginId == pluginId).firstOrNull;
    if (plugin == null) return;
    told[pluginId] = until.millisecondsSinceEpoch;
    await db.settingsDao.setSetting(settingKey, told);
    final site = plugin.site;
    await keepAlive.notifyFinished(
      id: 3000 + (pluginId.hashCode & 0xfffffff),
      title: '${plugin.name}: login expired',
      text: "Locked chapters can't be opened. Tap to log in.",
      route: site == null ? null : webViewLocation(site, pluginId: pluginId),
    );
  }
}

/// Above a novel's chapters when its source's login has run out and it has
/// locked chapters: one line for the whole novel, not one per chapter.
class ExpiredLoginBanner extends ConsumerWidget {
  const ExpiredLoginBanner({super.key, required this.pluginId, required this.hasLockedChapters});
  final String pluginId;
  final bool hasLockedChapters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!hasLockedChapters || !(ref.watch(loginStatusProvider(pluginId)).value?.expired ?? false)) return const SizedBox.shrink();
    final source = ref.watch(sourceSiteProvider(pluginId)).value;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Material(
        key: const ValueKey('login-banner'),
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.lock_outline, color: scheme.onSecondaryContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Your ${source?.name ?? 'source'} login has expired. Locked chapters can\'t be opened.',
                  style: TextStyle(color: scheme.onSecondaryContainer),
                ),
              ),
            ]),
            if (source?.site != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: () => context.push(webViewLocation(source!.site!, pluginId: pluginId)), child: const Text('Log in')),
              ),
          ]),
        ),
      ),
    );
  }
}

/// A line under an installed source: "Logged in, until" a date, or "Login expired"
/// with a button to log in again. Nothing for a source with no saved login.
class SourceLoginLine extends ConsumerWidget {
  const SourceLoginLine({super.key, required this.pluginId});
  final String pluginId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(loginStatusProvider(pluginId)).value;
    if (status == null || status.state == LoginState.none) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final expired = status.expired;
    final until = status.until == null ? null : MaterialLocalizations.of(context).formatMediumDate(status.until!.toLocal());
    final site = ref.watch(sourceSiteProvider(pluginId)).value?.site;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(expired ? Icons.lock_outline : Icons.check_circle_outline, size: 14, color: expired ? scheme.error : null),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          expired ? 'Login expired' : (until == null ? 'Logged in' : 'Logged in, until $until'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: expired ? scheme.error : null),
        ),
      ),
      if (expired && site != null)
        TextButton(
          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
          onPressed: () => context.push(webViewLocation(site, pluginId: pluginId)),
          child: const Text('Log in'),
        ),
    ]);
  }
}
