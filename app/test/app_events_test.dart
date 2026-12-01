// Who started it decides how a result is shown: what you asked for is a
// snackbar; what the app started itself is only a notification.
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/app.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/settings/app_settings.dart';

void main() {
  // Widget tests answer every HTTP request with 400; these two talk to a real local server.
  setUpAll(() => HttpOverrides.global = null);
  late AppServices services;
  late Directory dir;
  late String novelId;

  Future<void> settle(WidgetTester tester, [int rounds = 6]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> start(WidgetTester tester) async {
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_events');
      services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      novelId = await services.db.libraryDao.upsertNovel(const NovelInput(pluginId: 'p', path: '/a', name: 'Novel A'));
    });
    await tester.pumpWidget(ProviderScope(overrides: [servicesProvider.overrideWithValue(services)], child: const YxReaderApp()));
    await settle(tester);
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 4);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
    await tester.pump();
  }

  testWidgets('Update library, started by you, says how it went; the automatic check says nothing on screen', (tester) async {
    await start(tester);
    await tester.runAsync(() => services.updater.run(const UpdateSettings(), manual: false));
    await settle(tester);
    expect(find.byType(SnackBar), findsNothing, reason: 'the app started it: a notification only');

    await tester.runAsync(() => services.updater.run(const UpdateSettings(), manual: true));
    await settle(tester);
    expect(find.byType(SnackBar), findsOneWidget);
    await finish(tester);
  });

  testWidgets('a download you asked for says how it ended; an automatic one does not', (tester) async {
    await start(tester);
    final novel = (await tester.runAsync(() => services.db.libraryDao.novelById(novelId)))!;

    // The source isn't installed, so the chapter fails: an ending worth saying.
    services.downloads.enqueue(novel, ['/automatic']);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await settle(tester);
    expect(find.byType(SnackBar), findsNothing, reason: 'the app started it: a notification only');

    services.downloads.enqueue(novel, ['/asked'], manual: true);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await settle(tester);
    expect(find.textContaining('Novel A: downloaded 0 chapters, 1 failed'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('cancelling downloads says so', (tester) async {
    await start(tester);
    final novel = (await tester.runAsync(() => services.db.libraryDao.novelById(novelId)))!;
    services.downloads.enqueue(novel, ['/1', '/2', '/3'], manual: true);
    services.downloads.cancel(novel.id);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await settle(tester);
    expect(find.textContaining('Novel A: downloads cancelled'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('a Cloudflare prompt names the source as well as the address, which is often not its name', (tester) async {
    await start(tester);
    await tester.runAsync(() => services.db.sourcesDao.savePlugin(pluginId: 'anf', name: 'AllNovelFull', version: '1', code: '', site: 'https://novgo.net/'));
    final server = (await tester.runAsync(() async {
      final s = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      s.listen((r) {
        r.response.statusCode = 403;
        r.response.headers.set('cf-mitigated', 'challenge');
        r.response.write('<title>Just a moment...</title>');
        r.response.close();
      });
      return s;
    }))!;
    addTearDown(() => server.close(force: true));
    await tester.runAsync(() => services.http.send(BridgeRequest(url: 'http://127.0.0.1:${server.port}/x', method: 'GET', headers: const {}), pluginId: 'anf'));
    await settle(tester);
    expect(find.text('AllNovelFull (127.0.0.1) wants a Cloudflare check'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('an error response leaves its details in the log at debug level only', (tester) async {
    await start(tester);
    final server = (await tester.runAsync(() async {
      final s = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      s.listen((r) {
        r.response.statusCode = 403;
        r.response.headers.set('server', 'cloudflare');
        r.response.write('<title>Access denied</title>');
        r.response.close();
      });
      return s;
    }))!;
    addTearDown(() => server.close(force: true));
    Future<void> hit() => services.http.send(BridgeRequest(url: 'http://127.0.0.1:${server.port}/x', method: 'GET', headers: const {}), pluginId: 'anf');
    await tester.runAsync(hit);
    expect(services.log.entries.where((e) => e.details != null), isEmpty, reason: 'debug logging is off: the one-line warning only');
    expect(services.log.entries.where((e) => e.message.contains('→ 403')), isNotEmpty);

    services.log.debugEnabled = true;
    await tester.runAsync(hit);
    final detail = services.log.entries.where((e) => e.details != null).single;
    expect(detail.details, contains('title "Access denied"'));
    expect(detail.details, contains('behind Cloudflare but not treated as a challenge'));
    await finish(tester);
  });
}
