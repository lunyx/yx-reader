// The Chrome version in the user agent follows the WebView's.
import 'package:flutter_test/flutter_test.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/app_log.dart';
import 'package:yx_reader/core/chrome_version.dart';
import 'package:yx_reader/core/user_agent.dart';

void main() {
  late AppDatabase db;
  setUp(() {
    db = AppDatabase.memory();
    useChromeMajor(fallbackChromeMajor);
  });
  tearDown(() async {
    useChromeMajor(fallbackChromeMajor);
    await db.close();
  });

  test('the version is read from a user agent string', () {
    expect(chromeMajorOf('Mozilla/5.0 (Linux; Android 14; Pixel 8 Build/AP3A; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/159.0.7339.52 Mobile Safari/537.36'), 159);
    expect(chromeMajorOf('Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15'), isNull);
    expect(chromeMajorOf(''), isNull);
  });

  test('the user agent carries the version in use, and starts well past the old Chrome 130', () {
    expect(fallbackChromeMajor, greaterThan(150));
    expect(defaultUserAgent(), contains('Chrome/$fallbackChromeMajor.0.0.0'));
    useChromeMajor(171);
    expect(defaultUserAgent(), contains('Chrome/171.0.0.0'));
    expect(defaultUserAgent(), isNot(contains('Chrome/130')));
  });

  test('the WebView is asked once a week; the answer is kept and used at the next start', () async {
    var asked = 0;
    var clock = DateTime(2026, 11, 20);
    Future<String?> webview() async {
      asked++;
      return 'Mozilla/5.0 (Linux; Android 14; wv) AppleWebKit/537.36 Version/4.0 Chrome/${160 + asked}.0.1.2 Mobile Safari/537.36';
    }

    await ChromeVersion.refresh(db, readUserAgent: webview, now: () => clock);
    expect(chromeMajor, 161);
    clock = clock.add(const Duration(days: 3));
    await ChromeVersion.refresh(db, readUserAgent: webview, now: () => clock);
    expect(asked, 1, reason: 'within the week: not asked again');
    clock = clock.add(const Duration(days: 5));
    await ChromeVersion.refresh(db, readUserAgent: webview, now: () => clock);
    expect(asked, 2);
    expect(chromeMajor, 162);

    useChromeMajor(fallbackChromeMajor); // a new start
    await ChromeVersion.load(db);
    expect(chromeMajor, 162);
  });

  test('a WebView that gives no version, or fails, leaves the version as it was and does not throw', () async {
    final log = AppLog();
    await ChromeVersion.refresh(db, readUserAgent: () async => null, log: log);
    await ChromeVersion.refresh(db, readUserAgent: () async => 'Mozilla/5.0 Safari/605.1.15', log: log);
    await ChromeVersion.refresh(db, readUserAgent: () async => throw StateError('no webview here'), log: log);
    expect(chromeMajor, fallbackChromeMajor);
    await ChromeVersion.load(db);
    expect(chromeMajor, fallbackChromeMajor, reason: 'nothing was saved');
  });

  test('asking the real WebView where there is none (a test, a platform without one) does not throw', () async {
    await ChromeVersion.refresh(db);
    expect(chromeMajor, fallbackChromeMajor);
  });
}
