// Removes site prose from recorded HTTP responses while keeping everything
// plugins parse with: markup, attributes used for selection, URLs, JSON keys,
// numbers and short metadata (titles, names, labels).
//
// Prose (a run of text with >= 5 words, >= 30 letters across several words,
// or >= 15 CJK characters) has every letter
// replaced by x/X. Digits, punctuation and whitespace are kept. Redaction is
// idempotent (x stays x), which the safety test relies on: re-redacting a
// committed recording must not change it.
import 'dart:convert';
import 'dart:typed_data';

final _letter = RegExp(r'\p{L}', unicode: true);
final _upper = RegExp(r'\p{Lu}', unicode: true);
final _mark = RegExp(r'\p{M}', unicode: true);

final _cjk = RegExp(r'[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}\p{Script=Hangul}]', unicode: true);

/// True for text long enough to count as prose rather than metadata.
/// Text without whitespace (URLs, slugs, ids) is never prose, except CJK
/// runs, which don't use spaces between words.
bool isProse(String text) {
  final t = text.trim();
  final words = t.split(RegExp(r'\s+')).where((w) => _letter.hasMatch(w)).length;
  if (words >= 5) return true;
  if (_cjk.allMatches(t).length >= 15) return true;
  return words >= 2 && _letter.allMatches(t).length >= 30;
}

/// Replaces letters with x/X. With [preserveBytes], each character keeps its
/// UTF-8 byte length (needed inside length-prefixed binary formats). With
/// [jsEscapes], backslash escapes are left valid (`\uXXXX` letters become `x`).
String scramble(String text, {bool preserveBytes = false, bool jsEscapes = false}) {
  final out = StringBuffer();
  final runes = text.runes.toList();
  for (var i = 0; i < runes.length; i++) {
    final r = runes[i];
    final ch = String.fromCharCode(r);
    if (jsEscapes && ch == r'\' && i + 1 < runes.length) {
      final next = String.fromCharCode(runes[i + 1]);
      if (next == 'u' && i + 5 < runes.length) {
        final hex = String.fromCharCodes(runes.sublist(i + 2, i + 6));
        final code = int.tryParse(hex, radix: 16);
        if (code != null) {
          out.write(_letter.hasMatch(String.fromCharCode(code)) ? r'x' : '\\u$hex');
          i += 5;
          continue;
        }
      }
      out
        ..write(ch)
        ..write(next);
      i++;
      continue;
    }
    if (_letter.hasMatch(ch) || _mark.hasMatch(ch)) {
      final n = preserveBytes ? utf8.encode(ch).length : 1;
      final x = _upper.hasMatch(ch) ? 'X' : 'x';
      out.write(r < 128 || !preserveBytes ? x : x * n);
    } else {
      out.write(ch);
    }
  }
  return out.toString();
}

const _proseAttributes = {'content', 'title', 'alt', 'aria-label', 'placeholder', 'value'};
final _attr = RegExp(r'''([^\s=/>]+)(\s*=\s*)("([^"]*)"|'([^']*)')''');
final _numericEntity = RegExp(r'&#(x[0-9a-fA-F]+|[0-9]+);');

/// Redacts an HTML document or fragment in place: text between tags,
/// prose-carrying attributes, and string literals in inline scripts.
String redactHtml(String html, {bool preserveBytes = false, bool jsEscapes = false}) {
  final out = StringBuffer();
  var i = 0;
  while (i < html.length) {
    if (html.startsWith('<!--', i)) {
      final end = html.indexOf('-->', i + 4);
      final stop = end < 0 ? html.length : end + 3;
      out.write(html.substring(i, stop));
      i = stop;
    } else if (_isTagStart(html, i)) {
      final end = _tagEnd(html, i);
      final tag = html.substring(i, end);
      out.write(_redactTag(tag, preserveBytes: preserveBytes, jsEscapes: jsEscapes));
      i = end;
      final name = RegExp(r'^<([a-zA-Z0-9]+)').firstMatch(tag)?.group(1)?.toLowerCase();
      if ((name == 'script' || name == 'style') && !tag.endsWith('/>')) {
        final close = html.toLowerCase().indexOf('</$name', i);
        final stop = close < 0 ? html.length : close;
        final body = html.substring(i, stop);
        out.write(name == 'script' ? redactScript(body) : body);
        i = stop;
      }
    } else {
      var next = i + 1;
      while (next < html.length && !(_isTagStart(html, next) || html.startsWith('<!--', next))) {
        next++;
      }
      out.write(_redactText(html.substring(i, next), preserveBytes: preserveBytes, jsEscapes: jsEscapes));
      i = next;
    }
  }
  return out.toString();
}

bool _isTagStart(String s, int i) =>
    s.codeUnitAt(i) == 0x3c && i + 1 < s.length && RegExp(r'[a-zA-Z/!?]').hasMatch(s[i + 1]);

int _tagEnd(String s, int i) {
  String? quote;
  for (var j = i + 1; j < s.length; j++) {
    final c = s[j];
    if (quote != null) {
      if (c == quote) quote = null;
    } else if (c == '"' || c == "'") {
      quote = c;
    } else if (c == '>') {
      return j + 1;
    }
  }
  return s.length;
}

String _redactTag(String tag, {required bool preserveBytes, required bool jsEscapes}) =>
    tag.replaceAllMapped(_attr, (m) {
      final value = m.group(4) ?? m.group(5)!;
      if (!_proseAttributes.contains(m.group(1)!.toLowerCase()) || !isProse(value)) return m.group(0)!;
      final q = m.group(4) != null ? '"' : "'";
      return '${m.group(1)}${m.group(2)}$q${scramble(value, preserveBytes: preserveBytes, jsEscapes: jsEscapes)}$q';
    });

String _redactText(String text, {required bool preserveBytes, required bool jsEscapes}) {
  if (!isProse(text)) return text;
  // Numeric entities that encode letters become `x`, keeping their length.
  final withoutLetterEntities = text.replaceAllMapped(_numericEntity, (m) {
    final raw = m.group(1)!;
    final code = raw.startsWith('x') ? int.tryParse(raw.substring(1), radix: 16) : int.tryParse(raw);
    if (code == null || !_letter.hasMatch(String.fromCharCode(code))) return m.group(0)!;
    final digits = raw.startsWith('x') ? 'x${'78'.padLeft(raw.length - 1, '0')}' : '120'.padLeft(raw.length, '0');
    return '&#$digits;';
  });
  // Keep named entities (&amp;, &rsquo;, …) intact.
  return withoutLetterEntities.splitMapJoin(RegExp(r'&[a-zA-Z][a-zA-Z0-9]*;|&#[0-9a-fA-Fx]+;'),
      onMatch: (m) => m.group(0)!,
      onNonMatch: (s) => scramble(s, preserveBytes: preserveBytes, jsEscapes: jsEscapes));
}

final _jsString = RegExp(r'''"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'|`(?:\\.|[^`\\])*`''');

/// Redacts prose inside string literals of a script (e.g. embedded JSON state).
String redactScript(String js) => js.replaceAllMapped(_jsString, (m) {
      final lit = m.group(0)!;
      final q = lit[0];
      final inner = lit.substring(1, lit.length - 1);
      if (!isProse(inner)) return lit;
      final looksHtml = RegExp(r'<\\?/?[a-zA-Z][^>]*>').hasMatch(inner);
      if (!looksHtml) return '$q${scramble(inner, jsEscapes: true)}$q';
      // HTML inside a JS string: closing tags may be written `<\/p>`.
      final escapedSlash = inner.contains(r'<\/');
      final html = escapedSlash ? inner.replaceAll(r'<\/', '</') : inner;
      var red = redactHtml(html, jsEscapes: true);
      if (escapedSlash) red = red.replaceAll('</', r'<\/');
      return '$q$red$q';
    });

/// Redacts a decoded JSON value: prose strings are scrambled (HTML strings
/// are redacted as HTML); keys, numbers and short strings are kept.
Object? redactJson(Object? v) => switch (v) {
      final String s when isProse(s) =>
        RegExp(r'<\/?[a-zA-Z][^>]*>').hasMatch(s) ? redactHtml(s) : scramble(s),
      final Map<String, Object?> m => {for (final e in m.entries) e.key: redactJson(e.value)},
      final List<Object?> l => [for (final e in l) redactJson(e)],
      _ => v,
    };

/// Redacts a gRPC-web body (frames of `flag | u32 length | protobuf`).
/// Lengths are preserved, so frame and field headers stay valid.
Uint8List redactGrpcWeb(Uint8List body) {
  final out = Uint8List.fromList(body);
  var i = 0;
  while (i + 5 <= out.length) {
    final flag = out[i];
    final len = ByteData.sublistView(out, i + 1, i + 5).getUint32(0);
    final start = i + 5, end = start + len;
    if (end > out.length) break;
    if (flag & 0x80 == 0) {
      final red = redactProtobuf(Uint8List.sublistView(out, start, end));
      if (red != null) out.setRange(start, end, red);
    }
    i = end;
  }
  return out;
}

/// Redacts a protobuf message without a schema: length-delimited fields that
/// are printable UTF-8 prose are scrambled in place (byte length kept); other
/// length-delimited fields are tried as nested messages. Returns null if
/// [msg] isn't a well-formed message.
Uint8List? redactProtobuf(Uint8List msg) {
  final out = Uint8List.fromList(msg);
  var i = 0;
  (int, int)? varint(int at) {
    var value = 0, shift = 0, j = at;
    while (j < out.length && shift < 64) {
      final b = out[j++];
      value |= (b & 0x7f) << shift;
      if (b & 0x80 == 0) return (value, j);
      shift += 7;
    }
    return null;
  }

  while (i < out.length) {
    final key = varint(i);
    if (key == null || key.$1 >> 3 == 0) return null;
    i = key.$2;
    switch (key.$1 & 7) {
      case 0:
        final v = varint(i);
        if (v == null) return null;
        i = v.$2;
      case 1:
        i += 8;
      case 5:
        i += 4;
      case 2:
        final len = varint(i);
        if (len == null || len.$2 + len.$1 > out.length || len.$1 < 0) return null;
        final start = len.$2, end = start + len.$1;
        final field = Uint8List.sublistView(out, start, end);
        final text = _printableUtf8(field);
        if (text != null) {
          if (isProse(text)) {
            final looksHtml = RegExp(r'<\/?[a-zA-Z][^>]*>').hasMatch(text);
            final red = utf8.encode(looksHtml ? redactHtml(text, preserveBytes: true) : scramble(text, preserveBytes: true));
            if (red.length != field.length) return null; // never corrupt lengths
            out.setRange(start, end, red);
          }
        } else {
          final nested = redactProtobuf(Uint8List.fromList(field));
          if (nested != null) out.setRange(start, end, nested);
        }
        i = end;
      default:
        return null;
    }
    if (i > out.length) return null;
  }
  return out;
}

String? _printableUtf8(Uint8List bytes) {
  if (bytes.isEmpty) return null;
  try {
    final s = utf8.decode(bytes);
    return s.runes.every((r) => r >= 0x20 || r == 0x09 || r == 0x0a || r == 0x0d) ? s : null;
  } on FormatException {
    return null;
  }
}

/// Redacts plain text line by line.
String redactPlainText(String text) =>
    text.split('\n').map((line) => isProse(line) ? scramble(line) : line).join('\n');
