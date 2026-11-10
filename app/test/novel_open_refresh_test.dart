// Opening a library novel refreshes its chapter list in the background under
// the automatic-update rules; a manual refresh always fetches. A test plugin
// returns one more chapter each time it's asked, so the count shows fetches.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/novel/novel_screen.dart';
import 'package:yx_reader/settings/app_settings.dart';

const _plugin = r'''
let calls = 0;
exports.default = {
  id: 'tp', name: 'TP', site: 'https://tp.example/', version: '1.0.0',
  popularNovels: async () => [], searchNovels: async () => [],
  parseNovel: async (path) => {
    calls++;
    return { path, name: 'Novel', status: 'Ongoing',
      chapters: Array.from({ length: 3 + calls }, (_, i) => ({ name: 'Chapter ' + (i + 1), path: '/c/' + i })) };
  },
  parseChapter: async () => '<p>text</p>',
};''';

void main() {
  testWidgets('opening a library novel refreshes it when the automatic rules say so; manual refresh always does', (tester) async {
    late AppServices services;
    late Directory dir;
    late String id;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_open_refresh');
      services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      await services.db.sourcesDao.savePlugin(pluginId: 'tp', name: 'TP', version: '1.0.0', code: _plugin);
      id = await services.db.libraryDao.upsertNovel(const NovelInput(pluginId: 'tp', path: '/n', name: 'Novel', status: 'Ongoing'));
      await services.db.libraryDao.replaceChapters(id, [for (var i = 0; i < 3; i++) ChapterInput(path: '/c/$i', name: 'Chapter ${i + 1}', position: i)]);
      await services.db.libraryDao.setInLibrary(id, true);
      await services.db.libraryDao.setRead(id, ['/c/0'], read: true); // started
    });
    Future<void> setSettings(UpdateSettings s) => services.db.settingsDao.setSetting(updateSettingsKey, s.toJson());
    Future<void> makeOld() => services.db.customStatement(
        'UPDATE chapter_list_fetch SET fetched_at = ${DateTime.now().subtract(const Duration(hours: 5)).millisecondsSinceEpoch}');

    var opens = 0;
    Future<void> settle([int rounds = 10]) async {
      for (var i = 0; i < rounds; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    /// Prepares the data with no screen open (database work started from a
    /// screen can't finish while the test waits in real time), opens the
    /// novel screen, waits for any refresh to finish, and returns the chapter
    /// count shown.
    Future<int> open({Future<void> Function()? prepare}) async {
      await tester.pumpWidget(const SizedBox());
      await settle(3);
      if (prepare != null) await tester.runAsync(prepare);
      await tester.pumpWidget(ProviderScope(
        overrides: [servicesProvider.overrideWithValue(services)],
        child: MaterialApp(home: NovelScreen(key: ValueKey(opens++), pluginId: 'tp', path: '/n')),
      ));
      await settle(14);
      final text = tester.widget<Text>(find.textContaining(' chapters').first).data!;
      return int.parse(text.split(' ').first);
    }

    // Automatic checks off: never on open, however old the list is.
    expect(await open(prepare: makeOld), 3, reason: 'automatic checks are off');

    // On (every hour) and the list is old: refreshed in the background.
    expect(await open(prepare: () => setSettings(const UpdateSettings(intervalHours: 1))), 4, reason: 'old list, automatic checks on: refreshed on open');

    // Just fetched: not again.
    expect(await open(), 4, reason: 'fresh list: no refresh');

    // Novels you haven't started are skipped (default rule).
    expect(
      await open(prepare: () async {
        await services.db.libraryDao.resetProgress(id);
        await makeOld();
      }),
      4,
      reason: 'not started: skipped',
    );
    expect(await open(prepare: () => setSettings(const UpdateSettings(intervalHours: 1, skipNotStarted: false))), 5,
        reason: 'with that rule off, it is refreshed');

    // A manual refresh always fetches, whatever the list's age or the rules.
    expect(await open(prepare: () async {
      await setSettings(const UpdateSettings());
      await makeOld();
    }), 5, reason: 'automatic off again: not refreshed on open');
    await tester.tap(find.byTooltip('More'));
    await tester.pump(); // the menu opens
    await tester.pump(const Duration(milliseconds: 400)); // and finishes opening
    await tester.tap(find.text('Refresh chapters'));
    await settle(14);
    expect(find.text('6 chapters'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await settle(5);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
    await tester.pump();
  });
}
