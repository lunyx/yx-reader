import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/novel/novel_service.dart';

ChapterItem ch(String name, String? group) => ChapterItem(name: name, path: '/$name', page: group);

void main() {
  List<String> order(List<ChapterItem> list) => NovelService.sideStoriesLast(list).map((c) => c.name).toList();

  test('Wuxia World: a leading "Side Stories" group moves after the main story, keeping its order', () {
    expect(
      order([
        ch('Side Story 1', 'Side Stories'),
        ch('Side Story 2', 'Side Stories'),
        ch('Chapter 1', 'Chapters 1-99'),
        ch('Chapter 100', 'Chapters 100-199'),
      ]),
      ['Chapter 1', 'Chapter 100', 'Side Story 1', 'Side Story 2'],
    );
  });

  test('other extra groups move too; main groups keep the source order', () {
    expect(
      order([
        ch('Bonus 1', 'Bonus Chapters'),
        ch('Prologue', 'Volume 1'),
        ch('Omake', 'Extras'),
        ch('Ch 1', 'Volume 2'),
        ch('Afterword', 'Afterword'),
      ]),
      ['Prologue', 'Ch 1', 'Bonus 1', 'Omake', 'Afterword'],
    );
  });

  test('chapter titles never count, and lists without groups (or only side groups) are unchanged', () {
    final titles = [ch('Chapter 1: The Other Side', null), ch('Side Story 1', null), ch('Chapter 2: Inside', null)];
    expect(order(titles), ['Chapter 1: The Other Side', 'Side Story 1', 'Chapter 2: Inside']);
    final insideGroup = [ch('A', 'Inside Stories'), ch('B', 'Chapters 1-10')];
    expect(order(insideGroup), ['A', 'B'], reason: '"Inside" is not "side"');
    final onlySide = [ch('S1', 'Side Stories'), ch('S2', 'Side Stories')];
    expect(order(onlySide), ['S1', 'S2']);
  });

  test('a chapter list stored in the old order is re-sorted when the novel is opened, keeping reading state', () async {
    final dir = await Directory.systemTemp.createTemp('yx_order_test');
    final s = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false);
    addTearDown(() async {
      await s.dispose();
      await dir.delete(recursive: true);
    });
    final lib = s.db.libraryDao;
    final id = await lib.upsertNovel(const NovelInput(pluginId: 'wuxiaworld', path: '/ed', name: 'ED'));
    await lib.replaceChapters(id, [
      const ChapterInput(path: '/s1', name: 'Side Story 1', position: 0, section: 'Side Stories', number: 1),
      const ChapterInput(path: '/s2', name: 'Side Story 2', position: 1, section: 'Side Stories', number: 2),
      const ChapterInput(path: '/c1', name: 'Chapter 1', position: 2, section: 'Chapters 1-99', number: 3, releaseTime: 't'),
      const ChapterInput(path: '/c2', name: 'Chapter 2', position: 3, section: 'Chapters 1-99', number: 4),
    ]);
    await lib.setRead(id, ['/s2', '/c1'], read: true);

    expect(await s.novels.openNovel('wuxiaworld', '/ed'), id);
    final list = await lib.watchChapters(id).first;
    expect(list.map((c) => c.chapter.name), ['Chapter 1', 'Chapter 2', 'Side Story 1', 'Side Story 2']);
    expect(list.map((c) => c.read), [true, false, false, true], reason: 'state is per chapter path');
    expect((list.first.chapter.number, list.first.chapter.releaseTime), (3.0, 't'), reason: 'other fields kept');

    await s.novels.openNovel('wuxiaworld', '/ed'); // already in order: no change
    expect((await lib.watchChapters(id).first).map((c) => c.chapter.name), ['Chapter 1', 'Chapter 2', 'Side Story 1', 'Side Story 2']);
  });
}
