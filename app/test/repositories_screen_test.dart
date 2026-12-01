import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/sources/sources_screen.dart';

void main() {
  late AppServices services;
  late Directory dir;
  late HttpServer server;

  Future<void> start() async {
    dir = await Directory.systemTemp.createTemp('yx_repo_test');
    services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((r) async {
      await r.drain<void>();
      r.response.write(switch (r.uri.path) {
        '/plugins.min.json' => jsonEncode([
          {'id': 'a', 'name': 'A', 'site': 'https://a/', 'lang': 'English', 'version': '1.0.0', 'url': 'https://a/a.js'},
          {'id': 'broken'}, // missing fields: skipped
        ]),
        '/page.html' => '<html>not a repository</html>',
        _ => '{"not": "a list"}',
      });
      await r.response.close();
    });
  }

  Future<void> stop() async {
    await server.close(force: true);
    await services.dispose();
    await dir.delete(recursive: true);
  }

  testWidgets('with no repositories, Browse explains how to add one', (tester) async {
    await tester.runAsync(start);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [servicesProvider.overrideWithValue(services)],
        child: const MaterialApp(home: SourcesScreen()),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('Add a repository'), findsOneWidget, reason: 'Installed tab');
    await tester.tap(find.text('Available'));
    await tester.pumpAndSettle();
    expect(find.text('Add a plugin repository to see available sources.'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Repositories'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No repositories yet.'), findsOneWidget);
    expect(find.text('Add repository'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.runAsync(stop);
  });
}
