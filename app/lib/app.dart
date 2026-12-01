import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/app_events_listener.dart';
import 'core/page_transitions.dart';
import 'router.dart';
import 'settings/app_settings.dart';

class YxReaderApp extends ConsumerWidget {
  const YxReaderApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appThemeModeProvider).value ?? AppThemeMode.system;
    const seed = Colors.indigo;
    // Snack bars can always be closed (and time out even with an action button).
    const snackBars = SnackBarThemeData(showCloseIcon: true);
    final light = ThemeData(colorSchemeSeed: seed, useMaterial3: true, snackBarTheme: snackBars, pageTransitionsTheme: noPageTransitions);
    final dark = ThemeData(colorSchemeSeed: seed, useMaterial3: true, brightness: Brightness.dark, snackBarTheme: snackBars, pageTransitionsTheme: noPageTransitions);
    final amoled = dark.copyWith(
      scaffoldBackgroundColor: Colors.black,
      colorScheme: dark.colorScheme.copyWith(surface: Colors.black),
    );
    return MaterialApp.router(
      title: 'yx reader',
      theme: light,
      darkTheme: mode == AppThemeMode.amoled ? amoled : dark,
      themeMode: switch (mode) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.dark || AppThemeMode.amoled => ThemeMode.dark,
      },
      routerConfig: ref.watch(routerProvider),
      scaffoldMessengerKey: scaffoldMessengerKey,
      builder: (context, child) => AppEventsListener(child: child!),
    );
  }
}
