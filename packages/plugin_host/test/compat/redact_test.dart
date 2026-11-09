import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'support/redact.dart';

const prose = 'She walked into the old library and found the book she had lost years ago.';

void main() {
  test('URLs, slugs and short labels are never prose; CJK runs are', () {
    expect(isProse('/hidden-marriage/chapter-1-7-months-pregnant-and-alone.html'), isFalse);
    expect(isProse('https://novgo.net/most-popular?page=2&sort=views-desc-order'), isFalse);
    expect(isProse('Child of Light'), isFalse);
    expect(isProse('“You lazy bum! Are you up yet?”'), isTrue);
    expect(isProse('他走进了古老的图书馆，找到了多年前丢失的那本书。'), isTrue);
    expect(redactHtml('<option value="/novel/a-very-long-slug-with-many-hyphenated-parts">Ch 1</option>'),
        '<option value="/novel/a-very-long-slug-with-many-hyphenated-parts">Ch 1</option>');
  });

  group('redactHtml', () {
    test('scrambles prose, keeps markup, attributes, short metadata and digits', () {
      const html = '<div class="chapter-content" id="c1"><h1>Chapter 12: The Return</h1>'
          '<p>$prose</p><a href="/novel/x/chapter-13" title="Next">Next</a>'
          '<meta property="og:description" content="$prose"></div>';
      final red = redactHtml(html);
      expect(red, contains('<div class="chapter-content" id="c1">'));
      expect(red, contains('<h1>Chapter 12: The Return</h1>'));
      expect(red, contains('<a href="/novel/x/chapter-13" title="Next">Next</a>'));
      expect(red, isNot(contains('library')));
      expect(red, contains('<p>Xxx xxxxxx xxxx xxx xxx xxxxxxx xxx xxxxx xxx xxxx xxx xxx xxxx xxxxx xxx.</p>'));
      expect(red, contains('content="Xxx xxxxxx'));
      expect(red.length, html.length);
    });

    test('handles entities, comments, scripts and quoted > in attributes', () {
      final html = '<!-- $prose --><p data-x="a > b">$prose &amp; &#20013;&#25991;&#23383;&#31526;&#20018;&#38271;&#24230; more</p>'
          '<script>window.__STATE__ = {"summary": "$prose", "id": 5};</script><style>p{color:red}</style>';
      final red = redactHtml(html);
      expect(red, startsWith('<!-- $prose -->'), reason: 'comments are kept');
      expect(red, contains('data-x="a > b"'));
      expect(red, contains('&amp;'));
      expect(red, contains('&#00120;'));
      expect(red, isNot(contains('&#20013;')));
      expect(red, contains('"summary": "Xxx xxxxxx'));
      expect(red, contains('"id": 5'));
      expect(red, contains('p{color:red}'));
    });

    test('HTML inside script strings keeps its tags', () {
      final red = redactScript('var c = "<p>$prose<\\/p><p class=\\"n\\">x</p>";');
      expect(red, contains(r'<p>Xxx xxxxxx'));
      expect(red, contains(r'<\/p>'));
      expect(red, contains(r'<p class=\"n\">'));
    });

    test('is idempotent', () {
      final once = redactHtml('<p>$prose</p><script>var s = "$prose";</script>');
      expect(redactHtml(once), once);
    });
  });

  test('redactJson scrambles prose strings and HTML strings, keeps keys and short values', () {
    final red = redactJson({
      'name': 'Child of Light',
      'synopsis': prose,
      'content': '<p>$prose</p>',
      'items': [{'slug': 'child-of-light', 'chapters': 357}],
    });
    expect(red, {
      'name': 'Child of Light',
      'synopsis': scramble(prose),
      'content': '<p>${scramble(prose)}</p>',
      'items': [{'slug': 'child-of-light', 'chapters': 357}],
    });
  });

  test('redactGrpcWeb scrambles nested protobuf strings in place', () {
    // message Item { string name = 2; string content = 5; } wrapped as field 1 of Response.
    List<int> str(int field, String s) {
      final b = utf8.encode(s);
      return [field << 3 | 2, b.length, ...b];
    }
    final item = [...str(2, 'Chapter 1'), ...str(5, '<p>${prose.substring(0, 60)} café</p>')];
    final message = [1 << 3 | 2, item.length, ...item];
    final body = Uint8List.fromList([0, 0, 0, 0, message.length, ...message, 0x80, 0, 0, 0, 2, 0x0d, 0x0a]);
    final red = redactGrpcWeb(body);
    expect(red.length, body.length);
    final text = latin1.decode(red);
    expect(text, contains('Chapter 1'));
    expect(text, contains('<p>Xxx xxxxxx'));
    expect(text, contains('xxxx</p>'), reason: 'é keeps its 2-byte length as xx');
    expect(text, isNot(contains('library')));
    expect(red.sublist(red.length - 7), body.sublist(body.length - 7), reason: 'trailer frame untouched');
  });

  group('committed recordings', () {
    final files = Directory('test/compat/recordings').existsSync()
        ? Directory('test/compat/recordings').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.json')).toList()
        : <File>[];

    test('contain no credentials and no unredacted prose', () {
      for (final f in files) {
        final json = jsonDecode(f.readAsStringSync()) as Map<String, Object?>;
        final response = json['response']! as Map<String, Object?>;
        final headers = (response['headers'] as Map<String, Object?>).keys.toSet();
        expect(headers.intersection({'set-cookie', 'authorization', 'cookie'}), isEmpty, reason: f.path);
        final text = response['bodyText'] as String?;
        final type = (response['headers'] as Map<String, Object?>)['content-type'] as String? ?? '';
        if (text != null) {
          final trimmed = text.trimLeft();
          final again = (trimmed.startsWith('{') || trimmed.startsWith('['))
              ? jsonEncode(redactJson(jsonDecode(text)))
              : redactHtml(text);
          expect(again == text, isTrue, reason: '${f.path} contains prose that redaction would still change');
        } else if (type.contains('grpc')) {
          final bytes = base64.decode(response['bodyBase64']! as String);
          expect(redactGrpcWeb(bytes), bytes, reason: f.path);
        }
      }
    }, skip: files.isEmpty ? 'no recordings yet' : null);
  });
}
