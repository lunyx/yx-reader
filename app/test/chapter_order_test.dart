import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_host/plugin_host.dart';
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
}
