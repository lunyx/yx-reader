import 'dart:convert';
import 'dart:typed_data';

import 'package:charset/charset.dart' as cs;
import 'package:enough_convert/big5.dart' as big5;
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_services/plugin_services.dart';
import 'package:storage/storage.dart';

String jwt(int exp) {
  String part(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  return 'Bearer ${part({'alg': 'none'})}.${part({'exp': exp, 'sub': 'u'})}.sig';
}

void main() {
  group('session mirroring', () {
    late AppDatabase db;
    late SessionStore sessions;
    var now = DateTime.utc(2026, 11, 9);
    setUp(() {
      db = AppDatabase.memory();
      sessions = SessionStore(db.pluginDataDao, clock: () => now);
      addTearDown(db.close);
    });

    test('site scoping', () {
      const site = 'https://www.wuxiaworld.com/';
      expect(SessionStore.isUnderSite('api2.wuxiaworld.com', site), isTrue);
      expect(SessionStore.isUnderSite('wuxiaworld.com', site), isTrue);
      expect(SessionStore.isUnderSite('evilwuxiaworld.com', site), isFalse);
      expect(SessionStore.isUnderSite('wuxiaworld.com.evil.net', site), isFalse);
    });

    test('captured headers replay only to the exact host, and not after expiry', () async {
      const site = 'https://www.wuxiaworld.com/';
      final token = jwt(DateTime.utc(2026, 12, 9).millisecondsSinceEpoch ~/ 1000);
      expect(await sessions.capture(pluginId: 'ww', siteUrl: site, requestUrl: Uri.parse('https://tracker.example/x'), header: 'Authorization', value: token), isFalse);
      expect(await sessions.capture(pluginId: 'ww', siteUrl: site, requestUrl: Uri.parse('https://api2.wuxiaworld.com/x'), header: 'Authorization', value: token), isTrue);
      expect(await sessions.headersFor('ww', Uri.parse('https://api2.wuxiaworld.com/Chapters')), {'authorization': token});
      expect(await sessions.headersFor('ww', Uri.parse('https://www.wuxiaworld.com/')), isEmpty);
      expect(await sessions.headersFor('other', Uri.parse('https://api2.wuxiaworld.com/')), isEmpty);
      now = DateTime.utc(2026, 12, 10);
      expect(await sessions.headersFor('ww', Uri.parse('https://api2.wuxiaworld.com/Chapters')), isEmpty);
    });

    test('a login needs renewing once its token has run out or is about to; no login, a fresh one or an unreadable one do not', () async {
      const site = 'https://www.wuxiaworld.com/';
      final api = Uri.parse('https://api2.wuxiaworld.com/x');
      expect(await sessions.needsRenewal('ww'), isFalse, reason: 'never logged in');
      Future<void> save(DateTime exp) =>
          sessions.capture(pluginId: 'ww', siteUrl: site, requestUrl: api, header: 'Authorization', value: jwt(exp.millisecondsSinceEpoch ~/ 1000));
      await save(now.add(const Duration(days: 5)));
      expect(await sessions.needsRenewal('ww'), isFalse, reason: 'five days left: the site would not renew it yet');
      await save(now.add(const Duration(minutes: 5)));
      expect(await sessions.needsRenewal('ww'), isTrue, reason: 'about to run out');
      await save(now.subtract(const Duration(days: 1)));
      expect(await sessions.needsRenewal('ww'), isTrue, reason: 'already out');
      await save(now.add(const Duration(days: 30)));
      expect(await sessions.needsRenewal('ww'), isFalse, reason: 'a new token replaces the old one');
      await sessions.capture(pluginId: 'opaque', siteUrl: site, requestUrl: api, header: 'X-Csrf-Token', value: 'not-a-jwt');
      expect(await sessions.needsRenewal('opaque'), isFalse, reason: 'no expiry to judge');
    });

    test('the login status: none, good until a date, or run out; and the store says when it changes', () async {
      const site = 'https://www.wuxiaworld.com/';
      final api = Uri.parse('https://api2.wuxiaworld.com/x');
      expect(await sessions.statusOf('ww'), const LoginStatus(LoginState.none));
      final changed = <String>[];
      sessions.changes.listen(changed.add);
      final good = now.add(const Duration(days: 20));
      await sessions.capture(pluginId: 'ww', siteUrl: site, requestUrl: api, header: 'Authorization', value: jwt(good.millisecondsSinceEpoch ~/ 1000));
      final status = await sessions.statusOf('ww');
      expect(status.state, LoginState.active);
      expect(status.until, DateTime.fromMillisecondsSinceEpoch(good.millisecondsSinceEpoch ~/ 1000 * 1000, isUtc: true));
      now = now.add(const Duration(days: 21));
      expect((await sessions.statusOf('ww')).expired, isTrue);
      await sessions.capture(pluginId: 'other', siteUrl: site, requestUrl: api, header: 'X-Csrf-Token', value: 'opaque');
      expect(await sessions.statusOf('other'), const LoginStatus(LoginState.active), reason: 'no expiry to judge: counts as logged in');
      await sessions.clear('ww');
      expect((await sessions.statusOf('ww')).state, LoginState.none);
      await Future<void>.delayed(Duration.zero);
      expect(changed, ['ww', 'other', 'ww']);
    });

    test('JWT expiry parsing', () {
      expect(SessionStore.jwtExpiry(jwt(1800000000)), DateTime.fromMillisecondsSinceEpoch(1800000000000, isUtc: true));
      expect(SessionStore.jwtExpiry('Bearer opaque-token'), isNull);
    });
  });

  // Expected bytes come from the encoding standards, not from the codecs under
  // test (a round trip through one library can hide a broken table).
  test('decodes Chinese, Japanese and Korean legacy encodings (known bytes)', () {
    String d(String label, List<int> bytes) => decodeText(Uint8List.fromList(bytes), label);
    expect(d('gbk', [0xD6, 0xD0, 0xCE, 0xC4]), '中文');
    expect(d('GB2312', [0xB5, 0xDA, 0xD2, 0xBB, 0xD5, 0xC2]), '第一章');
    expect(d('gb18030', [0xB5, 0xDA, 0xD2, 0xBB, 0xD5, 0xC2]), '第一章');
    expect(d('big5', [0xA4, 0xA4, 0xA4, 0xE5]), '中文');
    expect(d('Shift_JIS', [0x93, 0xFA, 0x96, 0x7B, 0x82, 0xD0, 0x82, 0xE7]), '日本ひら');
    expect(d('euc-jp', [0xC6, 0xFC, 0xCB, 0xDC]), '日本');
    expect(d('euc-kr', [0xC7, 0xD1, 0xB1, 0xB9, 0xBE, 0xEE, 0x20, 0xC1, 0xA6, 0x31, 0xC0, 0xE5]), '한국어 제1장');
    expect(d('euc-kr', [0xC7, 0x41 - 1]), '\uFFFD@', reason: 'invalid pair: replacement, ASCII kept');
    expect(d('windows-1252', [0x63, 0x61, 0x66, 0xE9, 0x80]), 'café€');
    expect(() => d('klingon', [1]), throwsUnsupportedError);
  });

  test('round trip through the encoders too', () {
    expect(decodeText(Uint8List.fromList(cs.gbk.encode('第一章 天才')), 'gbk'), '第一章 天才');
    expect(decodeText(Uint8List.fromList(const big5.Big5Codec().encode('第一章 繁體')), 'big5'), '第一章 繁體');
    expect(decodeText(Uint8List.fromList(cs.shiftJis.encode('第一章 ひらがな')), 'Shift_JIS'), '第一章 ひらがな');
  });
}
