import 'dart:math' as math;

import 'package:storage/storage.dart';

import 'content.dart';

/// A saved position in [c] at normalized-text [offset]: the offset, the text's length, and the
/// text around it (so the spot is found again if the chapter's text changes).
TextAnchor anchorAt(ChapterContent c, int offset) {
  final t = c.normalizedText;
  final at = offset.clamp(0, t.length);
  return TextAnchor(
    offset: at,
    length: t.length,
    prefix: t.substring(math.max(0, at - 32), at),
    suffix: t.substring(at, math.min(t.length, at + 32)),
  );
}

/// The offset of saved anchor [a] in [c]: as stored if the text still matches, else where its
/// quote is found, else the same fraction of the way in.
int resolveAnchor(ChapterContent c, TextAnchor a) {
  final t = c.normalizedText;
  bool matchesAt(int o) =>
      o >= 0 && o <= t.length && t.substring(math.max(0, o - a.prefix.length), o) == a.prefix && t.startsWith(a.suffix, o);
  if (matchesAt(a.offset)) return a.offset;
  final quote = a.prefix + a.suffix;
  if (quote.isNotEmpty) {
    final at = t.indexOf(quote);
    if (at >= 0) return at + a.prefix.length;
  }
  return (a.fraction * t.length).round().clamp(0, t.length);
}
