import 'package:material_ui/material_ui.dart';

/// A screen replaces the one before it at once, and going back does the same:
/// no animation.
///
/// That is how the app has always behaved, but by accident: go_router (18) picks
/// a page type by looking for a `material_ui` `MaterialApp` above it, and with
/// Flutter's own `MaterialApp` it found none and used `NoTransitionPage`. With
/// `material_ui`'s `MaterialApp` it finds one and would animate every screen
/// (450 ms), so "no transitions" is now said here, in the theme, where it can be
/// changed on purpose.
class NoPageTransitionsBuilder extends PageTransitionsBuilder {
  const NoPageTransitionsBuilder();

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => Duration.zero;

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) => child;
}

/// The theme's page transitions: none, on every platform.
final noPageTransitions = PageTransitionsTheme(builders: {
  for (final platform in TargetPlatform.values) platform: const NoPageTransitionsBuilder(),
});
