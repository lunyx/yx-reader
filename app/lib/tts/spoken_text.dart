import 'dart:math' as math;

import '../reader/content.dart';
import 'pronunciations.dart';

/// One sentence to speak: where it sits in the paragraph as displayed ([start], [end) in the
/// block's text, for highlighting) and what is actually said ([text]: without footnote markers or
/// invisible characters, respelled).
typedef SpokenSentence = ({int start, int end, String text});

/// One paragraph to speak: its block and its sentences.
typedef TtsParagraph = ({int block, List<SpokenSentence> sentences});

/// The chapter's paragraphs to speak, from block [fromBlock] on. Images and scene breaks are
/// skipped, footnote markers ("[1]", superscripts) left out, and blocks in [skip] (notes shown in
/// popups instead) not read. [pronunciations] respell what is said.
/// With [fromOffset], the first block starts at that offset of its displayed text (see [spokenSentences]).
List<TtsParagraph> paragraphsFrom(ChapterContent content, {int fromBlock = 0, int fromOffset = 0, Set<int> skip = const {}, Pronunciations? pronunciations}) => [
      for (var b = fromBlock; b < content.blocks.length; b++)
        if (!skip.contains(b))
          if (content.blocks[b] case final TextBlock block)
            if (spokenSentences(block, pronunciations: pronunciations, from: b == fromBlock ? fromOffset : 0) case final sentences when sentences.isNotEmpty)
              (block: b, sentences: sentences),
    ];

/// [block]'s sentences, positioned in its displayed text, with what is said for each. With
/// [from] (an offset in the displayed text), only what is from there on: sentences that end
/// before it are left out, and the one it falls in starts at the beginning of the word at [from]
/// (TTS starts at the first word on screen, not at a paragraph's start above it).
List<SpokenSentence> spokenSentences(TextBlock block, {Pronunciations? pronunciations, int from = 0}) {
  final text = block.text;
  // Which characters are spoken: not those of footnote marker runs.
  final spoken = List<bool>.filled(text.length, true);
  var offset = 0;
  for (final r in block.runs) {
    if (r.noteId != null) spoken.fillRange(offset, offset + r.text.length, false);
    offset += r.text.length;
  }
  final out = <SpokenSentence>[];
  for (var (start, end) in sentenceRanges(text)) {
    if (end <= from) continue;
    if (start < from) {
      // Back to the start of the word [from] is in.
      var w = from.clamp(start, end);
      while (w > start && !_isSpace(text.codeUnitAt(w - 1))) {
        w--;
      }
      start = w;
    }
    final buffer = StringBuffer();
    for (var i = start; i < end; i++) {
      if (spoken[i]) buffer.writeCharCode(text.codeUnitAt(i));
    }
    var said = _clean(buffer.toString());
    if (pronunciations != null) said = pronunciations.apply(said);
    // Nothing to say in it ("…", "***", "—"): an online voice returns no audio for such text.
    if (_wordy.hasMatch(said)) out.add((start: start, end: end, text: said));
  }
  return out;
}

/// A block's spoken text in one piece (its sentences' texts).
String spokenText(TextBlock block) => spokenSentences(block).map((s) => s.text).join(' ');

String _clean(String s) => s.replaceAll(_plainMarker, '').replaceAll(_unspeakable, '').replaceAll(_spaces, ' ').trim();

final _plainMarker = RegExp(r'\[\d{1,3}\]');

/// Characters with nothing to say that break online voices: control characters XML
/// doesn't allow (the request is SSML, and an invalid one gets no audio back), and
/// invisible formatting characters web pages are full of (zero-width spaces and joiners,
/// direction marks, word joiners, byte order marks).
final _unspeakable = RegExp('[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F\u200B-\u200F\u202A-\u202E\u2060-\u2064\uFEFF\uFFFE\uFFFF]');
final _spaces = RegExp(r'\s+');

/// Has something to say: a letter or a digit, in any script.
final _wordy = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// The words of [s]: runs of non-spaces with a letter or digit in them.
Iterable<RegExpMatch> _wordsIn(String s) => _nonSpaces.allMatches(s).where((m) => _wordy.hasMatch(m[0]!));
final _nonSpaces = RegExp(r'\S+');

/// How many words of [text] start before [offset]: the index of the word starting there.
int wordsBefore(String text, int offset) => _wordsIn(text).takeWhile((m) => m.start < offset).length;

/// Where word [word] (counted from 0) of [sentence] starts in [blockText], its block's displayed
/// text, to continue at an interrupted word. The sentence's start when the words said don't line
/// up one for one with the words shown (a respelling into several words, a lone footnote marker).
int wordStart(String blockText, SpokenSentence sentence, int word) {
  if (word <= 0) return sentence.start;
  final shown = _wordsIn(blockText.substring(sentence.start, sentence.end)).toList();
  if (shown.length != _wordsIn(sentence.text).length || word >= shown.length) return sentence.start;
  return sentence.start + shown[word].start;
}

/// Sentence ends: . ! ? … (and CJK ones), with any closing quotes or brackets, then a space.
final _sentenceEnd = RegExp('[.!?…。！？]+["\'”’»)\\]]*\\s+');

/// Words a full stop doesn't end a sentence after.
const _abbreviations = {'mr', 'mrs', 'ms', 'dr', 'st', 'sr', 'jr', 'prof', 'mt', 'vs', 'etc', 'no', 'vol', 'ch', 'e.g', 'i.e'};

/// Longest piece handed to the engine at once (Android refuses input over about 4,000 characters).
const maxUtterance = 1000;

/// [text] split into sentences; a sentence longer than [max] is cut at a comma or space.
List<String> sentences(String text, {int max = maxUtterance}) => [for (final (a, z) in sentenceRanges(text, max: max)) text.substring(a, z)];

/// Where [text]'s sentences are ([start, end), surrounding spaces left out); a sentence longer
/// than [max] is cut at a comma or space.
List<(int, int)> sentenceRanges(String text, {int max = maxUtterance}) {
  final raw = <(int, int)>[];
  var start = 0;
  for (final m in _sentenceEnd.allMatches(text)) {
    if (_endsWithAbbreviation(text.substring(start, m.start + 1))) continue;
    raw.add((start, m.end));
    start = m.end;
  }
  if (start < text.length) raw.add((start, text.length));
  final out = <(int, int)>[];
  for (var (a, z) in raw) {
    (a, z) = _trim(text, a, z);
    while (z - a > max) {
      var cut = text.lastIndexOf(', ', a + max - 1); // the piece keeps its comma and stays within max
      if (cut < a + max ~/ 2) cut = text.lastIndexOf(' ', a + max);
      if (cut <= a) cut = a + max - 1;
      final (pa, pz) = _trim(text, a, cut + 1);
      if (pz > pa) out.add((pa, pz));
      (a, z) = _trim(text, cut + 1, z);
    }
    if (z > a) out.add((a, z));
  }
  return out;
}

(int, int) _trim(String text, int a, int z) {
  while (a < z && _isSpace(text.codeUnitAt(a))) {
    a++;
  }
  while (z > a && _isSpace(text.codeUnitAt(z - 1))) {
    z--;
  }
  return (a, z);
}

bool _isSpace(int c) => c == 0x20 || c == 0x0A || c == 0x0D || c == 0x09 || c == 0xA0;

bool _endsWithAbbreviation(String piece) {
  if (!piece.endsWith('.')) return false;
  final word = RegExp(r'(\S+)\.$').firstMatch(piece)?.group(1)?.toLowerCase().replaceAll(RegExp('^["\'“‘(]+'), '');
  return word != null && (_abbreviations.contains(word) || RegExp(r'^[a-z]$').hasMatch(word));
}

/// A run of sentences from one paragraph: paragraph [paragraph], its sentences from [firstSentence] on.
typedef ChunkPiece = ({int paragraph, int firstSentence, List<String> sentences});

/// The text an online voice is sent for [pieces]: sentences joined by spaces, paragraphs by line breaks.
String chunkText(List<ChunkPiece> pieces) => pieces.map((p) => p.sentences.join(' ')).join('\n');

/// Groups paragraphs into requests for an online voice as they are needed, reading them
/// on demand (so it can run on into later chapters): the first request is one paragraph
/// (so speech starts at once), then consecutive paragraphs are merged up to [max]
/// characters, so one-line dialogue doesn't become a request each. The second and third
/// requests are kept smaller (about 250 and 500 characters): a long request takes several seconds
/// to come back, and at the start nothing is buffered yet, so they arrive before the one playing
/// ends. A paragraph longer than the limit goes on its own, and one over three times [max] is
/// cut into sentence groups (the service refuses very long requests). [from] is the paragraph
/// to start at.
class RequestChunker {
  RequestChunker(this.paragraph, {this.max = 1000, int from = 0}) : _next = from;

  /// Paragraph i's sentences, or null past the end.
  final Future<List<String>?> Function(int index) paragraph;
  final int max;

  int _next;
  var _started = false;
  var _count = 0;
  final _groups = <ChunkPiece>[];

  /// This request's size limit: smaller for the second and third (see the class doc).
  int get _limit => _count == 1 ? math.min(max, 250) : (_count == 2 ? math.min(max, 500) : max);

  /// The next request, or null when all has been handed out.
  Future<List<ChunkPiece>?> next() async {
    final result = await _next0();
    if (result != null) _count++;
    return result;
  }

  Future<List<ChunkPiece>?> _next0() async {
    if (_groups.isNotEmpty) return [_groups.removeAt(0)];
    final pieces = <ChunkPiece>[];
    var length = 0;
    while (true) {
      final sentences = await paragraph(_next);
      if (sentences == null) break;
      final size = sentences.fold(0, (n, s) => n + s.length + 1) - 1;
      if (size > max * 3) {
        if (pieces.isNotEmpty) break;
        _groups.addAll(_sentenceGroups(_next++, sentences));
        _started = true;
        return [_groups.removeAt(0)];
      }
      if (pieces.isNotEmpty && length + 1 + size > _limit) break;
      pieces.add((paragraph: _next, firstSentence: 0, sentences: sentences));
      length += (pieces.length > 1 ? 1 : 0) + size;
      _next++;
      if (!_started) break;
    }
    _started = true;
    return pieces.isEmpty ? null : pieces;
  }

  /// A long paragraph's sentences grouped into pieces of at most [max] characters.
  List<ChunkPiece> _sentenceGroups(int p, List<String> sentences) {
    final groups = <ChunkPiece>[];
    var first = 0;
    var current = <String>[];
    var length = 0;
    for (var i = 0; i < sentences.length; i++) {
      final s = sentences[i];
      if (current.isNotEmpty && length + 1 + s.length > max) {
        groups.add((paragraph: p, firstSentence: first, sentences: current));
        first = i;
        current = [];
        length = 0;
      }
      current.add(s);
      length += (current.length > 1 ? 1 : 0) + s.length;
    }
    if (current.isNotEmpty) groups.add((paragraph: p, firstSentence: first, sentences: current));
    return groups;
  }
}

/// When each sentence in a request starts, from the service's word timings ([words]: each
/// word's text and its offset in 100-nanosecond units, in order). The words are matched in
/// order through the request's text ([chunkText]); a sentence starts at its first matched word.
/// A sentence with no matched word (a word the voice says differently) starts when the one
/// before did, so times never go backwards. The first sentence starts at once.
///
/// Each matched word after a sentence's first also gets a mark ([word] > 0: its index in the
/// sentence, see [wordsBefore]), so an interruption can be resumed at the word it cut.
List<({int paragraph, int sentence, int word, Duration time})> speechMarks(List<ChunkPiece> pieces, List<(String, int)> words) {
  final spans = <({int paragraph, int sentence, int start, int end, String text})>[];
  var pos = 0;
  for (final piece in pieces) {
    for (var j = 0; j < piece.sentences.length; j++) {
      final s = piece.sentences[j];
      spans.add((paragraph: piece.paragraph, sentence: piece.firstSentence + j, start: pos, end: pos + s.length, text: s));
      pos += s.length + 1; // the space or line break after it
    }
  }
  final text = chunkText(pieces).toLowerCase();
  final starts = List<int?>.filled(spans.length, null);
  final wordMarks = <({int span, int word, int ticks})>[];
  var cursor = 0, si = 0;
  for (final (word, ticks) in words) {
    final w = word.trim().toLowerCase();
    if (w.isEmpty) continue;
    final at = text.indexOf(w, cursor);
    if (at < 0) continue;
    cursor = at + w.length;
    while (si < spans.length - 1 && at >= spans[si].end) {
      si++;
    }
    starts[si] ??= ticks;
    final index = wordsBefore(spans[si].text, at - spans[si].start);
    if (index > 0) wordMarks.add((span: si, word: index, ticks: ticks));
  }
  final out = <({int paragraph, int sentence, int word, Duration time})>[];
  var previous = 0, next = 0;
  for (var i = 0; i < spans.length; i++) {
    final t = i == 0 ? 0 : math.max(previous, starts[i] ?? previous);
    previous = t;
    out.add((paragraph: spans[i].paragraph, sentence: spans[i].sentence, word: 0, time: Duration(microseconds: t ~/ 10)));
    for (; next < wordMarks.length && wordMarks[next].span == i; next++) {
      final m = wordMarks[next];
      final wt = math.max(t, m.ticks);
      out.add((paragraph: spans[i].paragraph, sentence: spans[i].sentence, word: m.word, time: Duration(microseconds: wt ~/ 10)));
    }
  }
  return out;
}
