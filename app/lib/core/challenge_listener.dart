import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../router.dart';
import 'services.dart';

/// Offers the in-app browser when a plugin request hits a Cloudflare challenge.
class ChallengeListener extends ConsumerStatefulWidget {
  const ChallengeListener({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<ChallengeListener> createState() => _ChallengeListenerState();
}

class _ChallengeListenerState extends ConsumerState<ChallengeListener> {
  StreamSubscription<Object?>? _sub;
  DateTime _lastShown = DateTime(0);

  @override
  void initState() {
    super.initState();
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
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
