import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/sources/blocked_sources.dart';
import 'package:yx_reader/sources/hide_source.dart';
import 'package:yx_reader/sources/uninstall_flow.dart';

const _code = '''
exports.default = {
  id: 'demo', name: 'Demo', site: 'https://demo.example/', version: '1.0.0',
  popularNovels: async () => [], searchNovels: async () => [],
  parseNovel: async (path) => ({ path, name: 'N', chapters: [] }), parseChapter: async () => '<p>x</p>',
};''';

void main() {
  late AppServices services;
  late BuildContext context;

  Future<void> start(WidgetTester tester) async {
    await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('yx_uninstall_test');
      services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      await services.db.sourcesDao.savePlugin(pluginId: 'demo', name: 'Demo', version: '1.0.0', code: _code);
    });
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      context = c;
      return const Scaffold();
    })));
  }

  Future<String> addNovel(WidgetTester tester, String name) => tester.runAsync(() async {
        final id = await services.db.libraryDao.upsertNovel(NovelInput(pluginId: 'demo', path: '/$name', name: name));
        await services.db.libraryDao.setInLibrary(id, true);
        return id;
      }).then((v) => v!);

  Future<void> pumpDialog(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('uninstall asks first, naming the library novels that come from the source', (tester) async {
    await start(tester);
    await addNovel(tester, 'Alpha Novel');
    await addNovel(tester, 'Bravo Novel');
    bool? result;
    final done = confirmUninstall(context, services, 'demo', 'Demo').then((v) => result = v);
    await pumpDialog(tester);
    expect(find.text('Uninstall Demo?'), findsOneWidget);
    expect(find.textContaining('2 novels in your library come from this source'), findsOneWidget);
    expect(find.text('• Alpha Novel'), findsOneWidget);
    expect(find.text('• Bravo Novel'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await pumpDialog(tester);
    await done;
    expect(result, isFalse);

    final again = confirmUninstall(context, services, 'demo', 'Demo').then((v) => result = v);
    await pumpDialog(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Uninstall'));
    await pumpDialog(tester);
    await again;
    expect(result, isTrue);
  });

  testWidgets('removing the last library novel of a source offers to uninstall it; earlier ones do not', (tester) async {
    await start(tester);
    final a = await addNovel(tester, 'Alpha');
    final b = await addNovel(tester, 'Bravo');

    await tester.runAsync(() => services.db.libraryDao.setInLibrary(a, false));
    final first = offerUninstallIfUnused(context, services, 'demo');
    await pumpDialog(tester);
    await first;
    expect(find.textContaining('last novel'), findsNothing, reason: 'Bravo is still there');

    await tester.runAsync(() => services.db.libraryDao.setInLibrary(b, false));
    final last = offerUninstallIfUnused(context, services, 'demo');
    await pumpDialog(tester);
    expect(find.textContaining('That was the last novel in your library from Demo'), findsOneWidget);
    await tester.tap(find.text('Keep'));
    await pumpDialog(tester);
    await last;
    expect(await tester.runAsync(() => services.db.sourcesDao.installedPluginById('demo')), isNotNull, reason: 'Keep leaves it installed');

    final again = offerUninstallIfUnused(context, services, 'demo');
    await pumpDialog(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Uninstall'));
    await pumpDialog(tester);
    await tester.runAsync(() => again);
    expect(await tester.runAsync(() => services.db.sourcesDao.installedPluginById('demo')), isNull);
  });

  testWidgets('hiding a source asks first, naming it; Cancel hides nothing', (tester) async {
    await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('yx_hide_test');
      services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
    });
    late WidgetRef ref;
    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: MaterialApp(home: Consumer(builder: (c, r, _) {
        ref = r;
        context = c;
        return const Scaffold();
      })),
    ));
    Future<Set<String>> blocked() async {
      final v = await tester.runAsync<Object?>(() => services.db.settingsDao.getSetting(blockedSourcesKey));
      return parseBlocked(v);
    }

    final first = confirmHideSource(context, ref, 'arcane', 'Arcane Translations');
    await pumpDialog(tester);
    expect(find.text('Hide Arcane Translations?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await pumpDialog(tester);
    await first;
    expect(await blocked(), isEmpty);

    final second = confirmHideSource(context, ref, 'arcane', 'Arcane Translations');
    await pumpDialog(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Hide'));
    await pumpDialog(tester);
    await tester.runAsync(() => second);
    expect(await blocked(), {'arcane'});
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
    await pumpDialog(tester);
    await tester.runAsync(() => services.dispose());
    await tester.pump();
  });
}
