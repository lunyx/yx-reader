// The app has no page transitions, said in the theme (see lib/core/page_transitions.dart).
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/app.dart';
import 'package:yx_reader/core/page_transitions.dart';
import 'package:yx_reader/core/services.dart';

void main() {
  test('every platform has the builder that does nothing and takes no time', () {
    for (final platform in TargetPlatform.values) {
      final builder = noPageTransitions.builders[platform];
      expect(builder, isA<NoPageTransitionsBuilder>(), reason: '$platform');
      expect(builder!.transitionDuration, Duration.zero);
      expect(builder.reverseTransitionDuration, Duration.zero);
    }
  });

  Future<void> openSecondScreen(WidgetTester tester, ThemeData theme) async {
    await tester.pumpWidget(MaterialApp(
      theme: theme,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('second')))), child: const Text('first')),
        ),
      ),
    ));
    await tester.tap(find.text('first'));
    await tester.pump(); // the route is built
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('with the app theme the new screen replaces the old one within a frame', (tester) async {
    await openSecondScreen(tester, ThemeData(pageTransitionsTheme: noPageTransitions));
    expect(find.text('second'), findsOneWidget);
    expect(find.text('first'), findsNothing, reason: 'no animation: the first screen is already gone');
  });

  testWidgets('the Material default would still be animating at that point (what the theme turns off)', (tester) async {
    await openSecondScreen(tester, ThemeData());
    expect(find.text('first'), findsOneWidget, reason: 'the 450 ms transition is under way');
    await tester.pumpAndSettle();
    expect(find.text('first'), findsNothing);
  });

  testWidgets('the app itself uses it, in the light and the dark theme', (tester) async {
    late AppServices services;
    late Directory dir;
    Future<void> settle([int rounds = 6]) async {
      for (var i = 0; i < rounds; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_transitions');
      services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
    });
    await tester.pumpWidget(ProviderScope(overrides: [servicesProvider.overrideWithValue(services)], child: const YxReaderApp()));
    await settle();
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    for (final theme in [app.theme!, app.darkTheme!]) {
      for (final platform in TargetPlatform.values) {
        expect(theme.pageTransitionsTheme.builders[platform], isA<NoPageTransitionsBuilder>(), reason: '$platform');
      }
    }
    await tester.pumpWidget(const SizedBox());
    await settle(4);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
    await tester.pump();
  });
}
