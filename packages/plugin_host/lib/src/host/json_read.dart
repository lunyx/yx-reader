// Lenient readers for plugin output: accept what LNReader tolerates, return
// null for anything unusable. Validation decisions live in models.dart.

String? readString(Object? v) {
  if (v is String) return v;
  if (v is num || v is bool) return v.toString();
  return null;
}

/// Non-empty after trimming, else null.
String? readNonEmpty(Object? v) {
  final s = readString(v)?.trim();
  return (s == null || s.isEmpty) ? null : s;
}

/// Single-line text (names, authors, chapter titles): whitespace runs,
/// including newlines from scraped HTML, become one space, and spaces before
/// punctuation are dropped ("A⏎   ,⏎ B" -> "A, B"). Null if empty.
String? readInline(Object? v) {
  final s = readString(v);
  return s == null ? null : tidyInline(s);
}

/// See [readInline].
String? tidyInline(String s) {
  final t = s
      .replaceAll(RegExp(r'[\s\u00a0\u3000]+'), ' ')
      .replaceAllMapped(RegExp(r' ([,.;:!?)\]、，。；：！？）])'), (m) => m[1]!)
      .replaceAllMapped(RegExp(r'([(\[（]) '), (m) => m[1]!)
      .trim();
  return t.isEmpty ? null : t;
}

num? readNum(Object? v) => v is num ? v : (v is String ? num.tryParse(v.trim()) : null);

int? readInt(Object? v) => readNum(v)?.toInt();

bool? readBool(Object? v) => v is bool ? v : null;

Map<String, Object?>? readMap(Object? v) => v is Map<String, Object?> ? v : null;

List<Object?>? readList(Object? v) => v is List<Object?> ? v : null;

List<String> readStringList(Object? v) =>
    readList(v)?.map(readString).whereType<String>().toList() ?? const [];
