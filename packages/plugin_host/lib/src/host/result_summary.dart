import 'models.dart';

// One-line summaries of plugin results for the debug log: enough to see what
// a source returned (counts, order, groups, previews) without the full data.

/// Indices of up to [n] items spread through a list of [length]: first, last
/// and evenly in between.
List<int> sampleIndices(int length, [int n = 5]) {
  if (length <= n) return [for (var i = 0; i < length; i++) i];
  return {for (var k = 0; k < n; k++) ((length - 1) * k / (n - 1)).round()}.toList();
}

String _ms(Duration d) => '${d.inMilliseconds} ms';

String _clip(String s, int max) {
  final t = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.length <= max ? t : '${t.substring(0, max)}…';
}

String summarizeChapters(List<ChapterItem> chapters) => [
      for (final i in sampleIndices(chapters.length))
        '#${i + 1} "${_clip(chapters[i].name, 60)}" ${chapters[i].path}'
            '${chapters[i].page == null ? '' : ' {${chapters[i].page}}'}'
            '${chapters[i].chapterNumber == null ? '' : ' n=${chapters[i].chapterNumber}'}',
    ].join(' · ');

String summarizeNovel(SourceNovel n, Duration took) =>
    '"${n.name}" · ${n.status.label} · ${n.author ?? 'no author'} · ${n.chapters.length} chapters'
    '${n.totalPages == null ? '' : ' (page 1 of ${n.totalPages})'} in ${_ms(took)}'
    '${n.chapters.isEmpty ? '' : '. Sample (source order): ${summarizeChapters(n.chapters)}'}';

String summarizeNovelList(List<NovelItem> novels, Duration took) {
  final names = novels.map((n) => '"${_clip(n.name, 40)}"').toList();
  final shown = names.length <= 4 ? names.join(', ') : '${names.take(2).join(', ')} … ${names.skip(names.length - 2).join(', ')}';
  return '${novels.length} novels in ${_ms(took)}${novels.isEmpty ? '' : ': $shown'}';
}

/// Length plus the start and end of the HTML (previews of locked chapters
/// are short and often end in "…").
String summarizeChapterHtml(String html, Duration took) {
  final flat = html.replaceAll(RegExp(r'\s+'), ' ').trim();
  final ends = flat.length <= 240 ? '"$flat"' : '"${flat.substring(0, 120)}" … "${flat.substring(flat.length - 120)}"';
  return '${html.length} chars in ${_ms(took)}: $ends';
}
