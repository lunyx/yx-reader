import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/tts/pronunciations.dart';
import 'package:yx_reader/tts/pronunciations_screen.dart';

void main() {
  testWidgets("a novel's list: add, edit, the same spelling replaces, delete; stored for that novel only", (tester) async {
    late AppServices services;
    late Directory dir;
    late String novelId;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_pronunciations');
      services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      novelId = await services.db.libraryDao.upsertNovel(const NovelInput(pluginId: 'test', path: '/n', name: 'N'));
    });
    Future<void> settle() async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    Future<List<Pronunciation>> stored() async =>
        Pronunciations.fromJson((await tester.runAsync(() => services.db.settingsDao.novelSettings(novelId)))![novelPronunciationsKey]);

    Future<void> enter(String written, String sayAs) async {
      await tester.enterText(find.byKey(const ValueKey('pronunciation-written')), written);
      await tester.enterText(find.byKey(const ValueKey('pronunciation-say-as')), sayAs);
      await tester.pump();
      await tester.tap(find.text('Save'));
      await settle();
    }

    await tester.pumpWidget(ProviderScope(
      overrides: [servicesProvider.overrideWithValue(services)],
      child: MaterialApp(home: PronunciationsScreen(novelId: novelId, novelName: 'N')),
    ));
    await settle();
    expect(find.textContaining('Names and words TTS should say differently'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('pronunciation-add')));
    await settle();
    await enter('Li Qi Ye', 'Lee Chee Ye');
    expect(await stored(), [(written: 'Li Qi Ye', sayAs: 'Lee Chee Ye')]);

    await tester.tap(find.widgetWithText(ListTile, 'Li Qi Ye'));
    await settle();
    await enter('Li Qi Ye', 'Lee Chee Yeh');
    expect(await stored(), [(written: 'Li Qi Ye', sayAs: 'Lee Chee Yeh')], reason: 'edited in place');

    await tester.tap(find.byKey(const ValueKey('pronunciation-add')));
    await settle();
    await enter('li qi ye', 'Lee Chi Yay');
    expect(await stored(), [(written: 'li qi ye', sayAs: 'Lee Chi Yay')], reason: 'the same spelling (ignoring case) replaces, no duplicate');
    expect(await tester.runAsync(() => services.db.settingsDao.getSetting(globalPronunciationsKey)), isNull, reason: 'the global list is untouched');

    await tester.tap(find.byTooltip('Delete'));
    await settle();
    expect(await stored(), isEmpty);

    await tester.pumpWidget(const SizedBox());
    await settle(); // let the database watchers close before the services shut down
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
  });
}
