import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/library/categories.dart';
import 'package:yx_reader/library/library_screen.dart';
import 'package:yx_reader/novel/novel_edit_screen.dart';

LibraryNovel entry(String name, {Set<String> categories = const {}}) => LibraryNovel(
      NovelRow(
          id: name, pluginId: 'p', path: '/$name', name: name, status: 'Ongoing', genres: const [], inLibrary: true,
          createdAt: DateTime(2026), updatedAt: DateTime(2026)),
      unread: 0, downloaded: 0, total: 0, categoryIds: categories,
    );

CategoryRow category(String id, String name) => CategoryRow(
    id: id, name: name, sort: 0, excludeFromUpdates: false, createdAt: DateTime(2026), updatedAt: DateTime(2026));

void main() {
  test('library views: All, Default (no category) and one category; a deleted category shows everything', () {
    final novels = [entry('A', categories: {'c1'}), entry('B', categories: {'c1', 'c2'}), entry('C')];
    List<String> names(String view, {Set<String> existing = const {'c1', 'c2'}}) =>
        filterByCategory(novels, view, existing).map((l) => l.novel.name).toList();
    expect(names(categoryAll), ['A', 'B', 'C']);
    expect(names(categoryDefault), ['C']);
    expect(names('c1'), ['A', 'B']);
    expect(names('c2'), ['B']);
    expect(names('c2', existing: {'c1'}), ['A', 'B', 'C'], reason: 'the category is gone');
  });

  test('All can hide categories: a novel in any hidden one is left out, even with another category; other views are unaffected', () {
    final novels = [entry('Reading only', categories: {'r'}), entry('Reading and dropped', categories: {'r', 'd'}), entry('Dropped', categories: {'d'}), entry('None')];
    List<String> names(String view, {Set<String> hidden = const {'d'}, Set<String> existing = const {'r', 'd'}}) =>
        filterByCategory(novels, view, existing, hiddenFromAll: hidden).map((l) => l.novel.name).toList();
    expect(names(categoryAll), ['Reading only', 'None']);
    expect(names('d'), ['Reading and dropped', 'Dropped'], reason: 'its own view still shows them');
    expect(names('r'), ['Reading only', 'Reading and dropped']);
    expect(names(categoryDefault), ['None']);
    expect(names(categoryAll, existing: {'r'}), ['Reading only', 'Reading and dropped', 'Dropped', 'None'], reason: 'a deleted category hides nothing');
    expect(names(categoryAll, hidden: {}), hasLength(4));
  });

  test('category helpers: counts, taken names, cover addresses', () {
    expect(categoryCounts([entry('A', categories: {'c1'}), entry('B', categories: {'c1', 'c2'}), entry('C')]), {'c1': 2, 'c2': 1});
    final all = [category('1', 'Reading'), category('2', 'Dropped')];
    expect(categoryNameTaken(' reading ', all), isTrue);
    expect(categoryNameTaken('Reading', all, exceptId: '1'), isFalse, reason: 'its own name');
    expect(categoryNameTaken('Archive', all), isFalse);
    expect(validCoverAddress(''), isTrue);
    expect(validCoverAddress('https://img.example/c.jpg'), isTrue);
    expect(validCoverAddress('ftp://x/y.jpg'), isFalse);
    expect(validCoverAddress('not an address'), isFalse);
    expect(validCoverAddress('https://'), isFalse);
  });

  group('screens', () {
    late AppServices services;
    late Directory dir;

    Future<void> start(WidgetTester tester) async {
      await tester.runAsync(() async {
        dir = await Directory.systemTemp.createTemp('yx_categories_test');
        services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
      });
    }

    Future<void> settle(WidgetTester tester, [int rounds = 6]) async {
      for (var i = 0; i < rounds; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump(const Duration(milliseconds: 60));
      }
    }

    Future<void> finish(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
      await settle(tester, 3);
      await tester.runAsync(() async {
        await services.dispose();
        await dir.delete(recursive: true);
      });
      await tester.pump();
    }

    Future<String> addNovel(WidgetTester tester, String name, {bool inLibrary = true}) => tester.runAsync(() async {
          final id = await services.db.libraryDao.upsertNovel(NovelInput(pluginId: 'p', path: '/$name', name: name));
          if (inLibrary) await services.db.libraryDao.setInLibrary(id, true);
          return id;
        }).then((v) => v!);

    Widget host(Widget screen) => ProviderScope(
          overrides: [servicesProvider.overrideWithValue(services)],
          child: MaterialApp(
            home: Builder(
              builder: (c) => Scaffold(
                body: Center(child: ElevatedButton(onPressed: () => Navigator.push(c, MaterialPageRoute<void>(builder: (_) => screen)), child: const Text('open'))),
              ),
            ),
          ),
        );

    testWidgets('edit novel: title, cover address and categories (pick existing, type a new one) are saved; blank resets', (tester) async {
      await start(tester);
      final id = await addNovel(tester, 'Source title');
      final reading = (await tester.runAsync(() => services.db.categoriesDao.ensureCategory('Reading')))!;
      await tester.pumpWidget(host(NovelEditScreen(novelId: id)));
      await tester.tap(find.text('open'));
      await settle(tester);

      await tester.enterText(find.widgetWithText(TextField, 'Title'), 'My own title');
      await tester.enterText(find.widgetWithText(TextField, 'Cover image address'), 'not an address');
      await tester.pump();
      expect(find.textContaining('Enter an address starting with'), findsOneWidget);
      expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Save')).onPressed, isNull, reason: 'a bad address cannot be saved');
      await tester.enterText(find.widgetWithText(TextField, 'Cover image address'), 'https://img.example/c.jpg');
      await tester.tap(find.widgetWithText(ActionChip, 'Reading')); // a suggestion: choose it
      await tester.pump();
      expect(find.widgetWithText(InputChip, 'Reading'), findsOneWidget, reason: 'now part of the field');
      await tester.enterText(find.byType(TextField).last, 'Archive');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(find.widgetWithText(InputChip, 'Archive'), findsOneWidget, reason: 'a new name waits for Save');
      expect(await tester.runAsync(() => services.db.categoriesDao.watchCategories().first), hasLength(1), reason: 'nothing created before Save');

      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await settle(tester);
      final novel = (await tester.runAsync(() => services.db.libraryDao.novelById(id)))!;
      expect((novel.customName, novel.customCover, novel.name), ('My own title', 'https://img.example/c.jpg', 'Source title'));
      final cats = (await tester.runAsync(() => services.db.categoriesDao.watchCategories().first))!;
      expect(cats.map((c) => c.name), ['Reading', 'Archive']);
      expect(await tester.runAsync(() => services.db.categoriesDao.categoriesOf(id)), {reading, cats.last.id});

      // Back again: the values are there; blank resets to the source's.
      await tester.pumpAndSettle(); // the screen has closed
      await tester.tap(find.text('open'));
      await settle(tester, 14);
      expect(tester.widget<TextField>(find.byType(TextField).first).controller!.text, 'My own title');
      await tester.enterText(find.widgetWithText(TextField, 'Title'), ''); // blank: the source's again
      await tester.enterText(find.widgetWithText(TextField, 'Cover image address'), '');
      tester.widget<InputChip>(find.widgetWithText(InputChip, 'Reading')).onDeleted!(); // remove from the field
      await tester.pump();
      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await settle(tester, 10);
      final reset = (await tester.runAsync(() => services.db.libraryDao.novelById(id)))!;
      expect((reset.customName, reset.customCover), (null, null));
      expect(await tester.runAsync(() => services.db.categoriesDao.categoriesOf(id)), {cats.last.id});
      await finish(tester);
    });

    testWidgets('edit novel: typing an existing category name selects it instead of creating a duplicate; not-in-library novels have no categories', (tester) async {
      await start(tester);
      final id = await addNovel(tester, 'A');
      final loose = await addNovel(tester, 'B', inLibrary: false);
      await tester.runAsync(() => services.db.categoriesDao.ensureCategory('Reading'));
      await tester.pumpWidget(host(NovelEditScreen(novelId: id)));
      await tester.tap(find.text('open'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).last, ' reading ');
      await tester.pump();
      expect(find.textContaining('New:'), findsNothing, reason: 'it exists already, so no second one is offered');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(find.widgetWithText(InputChip, 'Reading'), findsOneWidget, reason: 'the existing category is chosen');
      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await settle(tester);
      expect(await tester.runAsync(() => services.db.categoriesDao.watchCategories().first), hasLength(1));

      await tester.pumpWidget(host(NovelEditScreen(novelId: loose)));
      await settle(tester, 3);
      await tester.tap(find.text('open'));
      await settle(tester, 14);
      expect(find.textContaining('Add the novel to your library to put it in categories'), findsOneWidget);
      expect(find.text('Add a category'), findsNothing);
      await finish(tester);
    });

    testWidgets('categories screen: add (no duplicates), edit, skip in updates, delete with the number of novels', (tester) async {
      await start(tester);
      final a = await addNovel(tester, 'A');
      final b = await addNovel(tester, 'B');
      await tester.pumpWidget(host(const CategoriesScreen()));
      await tester.tap(find.text('open'));
      await settle(tester);
      expect(find.textContaining('Novels you add go to Default'), findsOneWidget);

      await tester.tap(find.text('New category'));
      await settle(tester, 3);
      await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Dropped');
      await tester.tap(find.byType(Switch));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await settle(tester);
      final dropped = (await tester.runAsync(() => services.db.categoriesDao.watchCategories().first))!.single;
      expect((dropped.name, dropped.excludeFromUpdates), ('Dropped', true));
      expect(find.text('0 novels · skips updates'), findsOneWidget);

      await tester.tap(find.text('New category'));
      await settle(tester, 3);
      await tester.enterText(find.widgetWithText(TextField, 'Name'), ' dropped ');
      await tester.pump();
      expect(find.text('There is already a category with this name'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save')).onPressed, isNull);
      await tester.tap(find.text('Cancel'));
      await settle(tester, 3);

      await tester.runAsync(() => services.db.categoriesDao.setNovelCategories(a, {dropped.id}));
      await tester.runAsync(() => services.db.categoriesDao.setNovelCategories(b, {dropped.id}));
      await settle(tester);
      expect(find.text('2 novels · skips updates'), findsOneWidget);

      await tester.tap(find.text('Dropped'));
      await settle(tester, 3);
      await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Archive');
      await tester.tap(find.byType(Switch)); // no longer skipped
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await settle(tester);
      expect(find.text('2 novels'), findsOneWidget);
      expect(find.text('Archive'), findsOneWidget);

      await tester.tap(find.text('Archive'));
      await settle(tester, 3);
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await settle(tester, 3);
      expect(find.text('Deleting a category does not affect its novels.'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await settle(tester);
      expect(await tester.runAsync(() => services.db.categoriesDao.watchCategories().first), isEmpty);
      expect((await tester.runAsync(() => services.db.libraryDao.watchLibrary().first))!.length, 2, reason: 'the novels stay');
      await finish(tester);
    });

    testWidgets('library: chips appear with categories, filter the grid, and the choice is remembered', (tester) async {
      await start(tester);
      final a = await addNovel(tester, 'Alpha Novel');
      await addNovel(tester, 'Bravo Novel');
      final reading = (await tester.runAsync(() => services.db.categoriesDao.ensureCategory('Reading')))!;
      await tester.runAsync(() => services.db.categoriesDao.setNovelCategories(a, {reading}));
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [servicesProvider.overrideWithValue(services)],
        child: const MaterialApp(home: LibraryScreen()),
      ));
      await settle(tester);
      expect(find.widgetWithText(ChoiceChip, 'Reading'), findsOneWidget);
      expect(find.text('Alpha Novel'), findsOneWidget);
      expect(find.text('Bravo Novel'), findsOneWidget, reason: 'All');

      await tester.tap(find.widgetWithText(ChoiceChip, 'Reading'));
      await settle(tester);
      expect(find.text('Alpha Novel'), findsOneWidget);
      expect(find.text('Bravo Novel'), findsNothing);
      expect(await tester.runAsync(() => services.db.settingsDao.getSetting(libraryCategoryKey)), reading, reason: 'remembered');

      await tester.tap(find.widgetWithText(ChoiceChip, 'Default'));
      await settle(tester);
      expect(find.text('Alpha Novel'), findsNothing);
      expect(find.text('Bravo Novel'), findsOneWidget);

      // Long press All: hide Reading from it.
      await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
      await settle(tester);
      expect(find.byIcon(Icons.visibility_off_outlined), findsNothing);
      await tester.longPress(find.widgetWithText(ChoiceChip, 'All'));
      await settle(tester, 3);
      expect(find.text('Hide from All'), findsOneWidget);
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Reading'));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await settle(tester);
      expect(await tester.runAsync(() => services.db.settingsDao.getSetting(libraryAllHiddenKey)), [reading]);
      expect(find.text('Alpha Novel'), findsNothing, reason: 'hidden from All');
      expect(find.text('Bravo Novel'), findsOneWidget);
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget, reason: 'All says it hides something');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Reading'));
      await settle(tester);
      expect(find.text('Alpha Novel'), findsOneWidget, reason: 'still in its own view');
      await finish(tester);
    });
  });
}
