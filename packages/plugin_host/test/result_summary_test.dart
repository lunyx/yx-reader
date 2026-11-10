import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:plugin_host/src/host/result_summary.dart';

void main() {
  test('sample indices: first, last and evenly in between', () {
    expect(sampleIndices(7212), [0, 1803, 3606, 5408, 7211]);
    expect(sampleIndices(3), [0, 1, 2]);
    expect(sampleIndices(0), isEmpty);
  });

  test('a chapter list summary shows count, order and groups at a glance', () {
    final novel = SourceNovel(
      path: '/ed',
      name: "Emperor's Domination",
      status: NovelStatus.completed,
      author: 'Yan Bi Xiao Sheng',
      chapters: [
        const ChapterItem(name: 'Side Story 1', path: '/s1', page: 'Side Stories', chapterNumber: 1),
        for (var i = 1; i <= 9; i++) ChapterItem(name: 'Chapter $i', path: '/c$i', page: 'Chapters 1-99', chapterNumber: i + 1),
      ],
    );
    final s = summarizeNovel(novel, const Duration(milliseconds: 2900));
    expect(s, startsWith('"Emperor\'s Domination" · Completed · Yan Bi Xiao Sheng · 10 chapters in 2900 ms. Sample (source order): '));
    expect(s, contains('#1 "Side Story 1" /s1 {Side Stories} n=1'));
    expect(s, contains('#10 "Chapter 9" /c9 {Chapters 1-99} n=10'));
    expect('#'.allMatches(s.substring(s.indexOf('Sample'))).length, 5);
  });

  test('chapter HTML: length with the start and end, whitespace collapsed', () {
    final preview = '<p>${'word ' * 60}</p>\n\n<p>Within the Six Elders, with the exception of Cao Xiong,...</p>';
    final s = summarizeChapterHtml(preview, const Duration(milliseconds: 800));
    expect(s, startsWith('${preview.length} chars in 800 ms: "<p>word word'));
    expect(s, endsWith('with the exception of Cao Xiong,...</p>"'));
    expect(summarizeChapterHtml('<p>short</p>', Duration.zero), '12 chars in 0 ms: "<p>short</p>"');
  });

  test('novel lists: count plus the first and last two', () {
    final list = [for (var i = 1; i <= 20; i++) NovelItem(name: 'Novel $i', path: '/$i')];
    expect(summarizeNovelList(list, const Duration(milliseconds: 5)), '20 novels in 5 ms: "Novel 1", "Novel 2" … "Novel 19", "Novel 20"');
  });
}
