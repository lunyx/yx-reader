import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/core/app_log.dart';

void main() {
  test('debug entries only while debug logging is on; problems always kept', () {
    final log = AppLog();
    log.debug(LogSource.network, 'GET a');
    log.warn(LogSource.network, 'GET b failed');
    expect(log.entries.map((e) => e.message), contains('GET b failed'));
    expect(log.entries.map((e) => e.message), isNot(contains('GET a')));
    log.debugEnabled = true;
    log.debug(LogSource.network, 'GET c');
    expect(log.entries.map((e) => e.message), contains('GET c'));
  });

  test('secrets are masked, URLs stay readable', () {
    const jwt = 'eyJhbGciOiJSUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.c2lnbmF0dXJlLXNpZ25hdHVyZQ';
    final r = AppLog.redact('Captured authorization for api2.wuxiaworld.com: Bearer $jwt');
    expect(r, isNot(contains(jwt)));
    expect(r, contains('api2.wuxiaworld.com'));
    expect(AppLog.redact('GET https://x.com/api?page=2&token=abcdef123456 → 200'), allOf(contains('page=2'), isNot(contains('abcdef123456'))));
    expect(AppLog.redact('cookie: cf_clearance=secretvalue123'), isNot(contains('secretvalue123')));
    expect(AppLog.redact('GET https://novgo.net/most-popular → 200'), 'GET https://novgo.net/most-popular → 200');
  });

  test('export has a header and the entries', () {
    final log = AppLog()..debugEnabled = true;
    log.error(LogSource.plugin, 'parse failed', error: 'TypeError: x');
    final text = log.export(appVersion: '9.9.9');
    expect(text, startsWith('yx reader 9.9.9 log'));
    expect(text, contains('parse failed'));
    expect(text, contains('TypeError: x'));
  });
}
