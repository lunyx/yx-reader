import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/app.dart';
import 'package:yx_reader/core/keep_alive.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/novel/novel_screen.dart';
import 'package:yx_reader/router.dart';

class _Notifications extends NoKeepAlive {
  final taps = StreamController<String>.broadcast();
  @override
  Stream<String> get openRequests => taps.stream;
}

void main() {
  testWidgets('a notification opens Library > novel: Back goes to the Library, not the previous screen', (tester) async {
    late AppServices services;
    late Directory dir;
    final notifications = _Notifications();
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_nav_test');
      services = await AppServices.create(
          db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false, keepAlive: notifications);
      for (final n in ['A', 'B']) {
        await services.db.libraryDao.upsertNovel(NovelInput(pluginId: 'p', path: '/$n', name: 'Novel $n'));
      }
    });
    Future<void> settle([int rounds = 8]) async {
      for (var i = 0; i < rounds; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    late ProviderContainer container;
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: Consumer(builder: (context, ref, _) {
        container = ProviderScope.containerOf(context);
        return const YxReaderApp();
      }),
    ));
    await settle();
    final router = container.read(routerProvider);

    // Somewhere unrelated: Browse tab, then novel A.
    router.go('/browse');
    router.push(novelLocation('p', '/A'));
    await settle();
    expect(find.widgetWithText(AppBar, 'Novel A'), findsOneWidget);

    notifications.taps.add(novelLocation('p', '/B'));
    await settle();
    expect(find.byType(NovelScreen), findsOneWidget, reason: 'novel A was discarded');
    expect(find.widgetWithText(AppBar, 'Novel B'), findsOneWidget);

    await tester.binding.handlePopRoute(); // Back
    await settle();
    expect(find.byType(NovelScreen), findsNothing);
    expect(find.widgetWithText(AppBar, 'Library'), findsOneWidget);
    expect(router.canPop(), isFalse, reason: 'Back again leaves the app');

    await tester.pumpWidget(const SizedBox());
    await settle(5);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
    await tester.pump();
  });

  testWidgets('a notification for library updates opens the Updates tab; Back goes to the Library', (tester) async {
    late AppServices services;
    late Directory dir;
    final notifications = _Notifications();
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_nav_updates_test');
      services = await AppServices.create(
          db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false, keepAlive: notifications);
      await services.db.libraryDao.upsertNovel(const NovelInput(pluginId: 'p', path: '/A', name: 'Novel A'));
    });
    Future<void> settle([int rounds = 8]) async {
      for (var i = 0; i < rounds; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    late ProviderContainer container;
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: Consumer(builder: (context, ref, _) {
        container = ProviderScope.containerOf(context);
        return const YxReaderApp();
      }),
    ));
    await settle();
    final router = container.read(routerProvider);
    router.push(novelLocation('p', '/A'));
    await settle();
    expect(find.byType(NovelScreen), findsOneWidget);

    notifications.taps.add(updatesLocation);
    await settle();
    expect(find.byType(NovelScreen), findsNothing);
    expect(find.widgetWithText(AppBar, 'Updates'), findsOneWidget);
    expect(find.text('Updates'), findsWidgets, reason: 'also a tab in the navigation bar');

    await tester.binding.handlePopRoute(); // Back: from another tab to the Library first
    await settle();
    expect(find.widgetWithText(AppBar, 'Library'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await settle(5);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
    await tester.pump();
  });
}
