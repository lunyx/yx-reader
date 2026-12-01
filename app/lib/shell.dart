import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

/// Bottom navigation on narrow windows, a side rail on wide ones (unfolded
/// foldables, tablets, desktop). Switches as soon as the window size changes.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  static const _destinations = [
    (Icons.collections_bookmark_outlined, Icons.collections_bookmark, 'Library'),
    (Icons.new_releases_outlined, Icons.new_releases, 'Updates'),
    (Icons.history_outlined, Icons.history, 'History'),
    (Icons.explore_outlined, Icons.explore, 'Browse'),
    (Icons.settings_outlined, Icons.settings, 'Settings'),
  ];

  void _go(int i) => shell.goBranch(i, initialLocation: i == shell.currentIndex);

  static const _system = MethodChannel('yx_reader/system');

  /// Android: Back from Library sends the app to the background, as Android
  /// 12+ does for launcher apps, so the session (reading place, the debug log)
  /// survives; finishing would end it.
  static bool get _toBackground => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Widget build(BuildContext context) {
    // Back at the top of another tab goes to Library first; only Back from
    // Library leaves the app.
    return PopScope(
      canPop: shell.currentIndex == 0 && !_toBackground,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (shell.currentIndex != 0) return shell.goBranch(0);
        try {
          await _system.invokeMethod<bool>('moveToBack');
        } on PlatformException {
          await SystemNavigator.pop();
        } on MissingPluginException {
          await SystemNavigator.pop();
        }
      },
      child: _layout(context),
    );
  }

  Widget _layout(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 640;
    if (wide) {
      return Scaffold(
        body: Row(children: [
          NavigationRail(
            selectedIndex: shell.currentIndex,
            onDestinationSelected: _go,
            labelType: NavigationRailLabelType.all,
            destinations: [
              for (final (icon, selected, label) in _destinations)
                NavigationRailDestination(icon: Icon(icon), selectedIcon: Icon(selected), label: Text(label)),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: shell),
        ]),
      );
    }
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: _go,
        destinations: [
          for (final (icon, selected, label) in _destinations)
            NavigationDestination(icon: Icon(icon), selectedIcon: Icon(selected), label: label),
        ],
      ),
    );
  }
}
