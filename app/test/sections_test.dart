import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/novel/sections.dart';

ChapterWithState c(String name, int pos, String section) =>
    ChapterWithState(ChapterRow(id: pos, novelId: 'n', path: '/$name', name: name, section: section, position: pos), null, downloaded: false);

void main() {
  test('sections are ordered by where their first chapter sits; bare numbers are named "Section N"', () {
    final s = sectionsOf([c('a', 0, '1'), c('b', 1, '1'), c('s', 2, 'Side Stories'), c('d', 3, '2')]);
    expect(s.map((x) => x.name), ['Section 1', 'Side Stories', 'Section 2']);
    expect(s.first.chapters.map((x) => x.chapter.name), ['a', 'b']);
    expect(sectionsOf([c('v', 0, 'Volume 2'), c('w', 1, 'Volume 1')]).map((x) => x.name), ['Volume 2', 'Volume 1'],
        reason: 'list order, not alphabetical');
  });

  test('grouping: never with fewer than two sections; book folders always; online by its own choice, else the default', () {
    bool g(int n, {bool bookFolder = false, GroupMode m = GroupMode.followDefault, bool def = false}) =>
        isGrouped(sectionCount: n, bookFolder: bookFolder, mode: m, defaultOn: def);
    expect(g(1, bookFolder: true, m: GroupMode.on, def: true), isFalse);
    expect(g(3, bookFolder: true, m: GroupMode.off), isTrue);
    expect(g(3), isFalse, reason: 'online: off by default');
    expect(g(3, def: true), isTrue);
    expect(g(3, m: GroupMode.on), isTrue);
    expect(g(3, m: GroupMode.off, def: true), isFalse);
  });

  test('settings and the per-novel mode read back, falling back to the defaults', () {
    expect(ChapterListSettings.fromJson(const ChapterListSettings(groupOnlineBySection: true).toJson()).groupOnlineBySection, isTrue);
    expect(ChapterListSettings.fromJson(null).groupOnlineBySection, isFalse);
    expect(groupModeFromJson('on'), GroupMode.on);
    expect(groupModeFromJson(null), GroupMode.followDefault);
    expect(groupModeFromJson('nonsense'), GroupMode.followDefault);
  });

  test('outside the chapter list the section is named only for grouped novels', () {
    String l(String? section, {int count = 2, GroupMode? mode, bool def = false}) =>
        chapterLabel('Chapter 3', section, sectionCount: count, mode: mode, defaultOn: def);
    expect(l('Volume 2', def: true), 'Volume 2 · Chapter 3');
    expect(l('2', mode: GroupMode.on), 'Section 2 · Chapter 3');
    expect(l('Volume 2'), 'Chapter 3', reason: 'not grouped by default');
    expect(l('Volume 2', mode: GroupMode.off, def: true), 'Chapter 3');
    expect(l('Volume 2', count: 1, mode: GroupMode.on), 'Chapter 3', reason: 'one section: nothing to tell apart');
    expect(l(null, mode: GroupMode.on), 'Chapter 3', reason: 'chapter no longer listed');
  });
}
