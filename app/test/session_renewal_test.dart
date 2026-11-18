// A saved login that has run out is renewed in a hidden browser before its
// source's novels are checked in a library update.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_services/plugin_services.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/app_log.dart';
import 'package:yx_reader/library/library_updater.dart';
import 'package:yx_reader/settings/app_settings.dart';
import 'package:yx_reader/webview/capture_script.dart';
import 'package:yx_reader/webview/session_renewer.dart';

String jwt(DateTime exp) {
  String part(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  return 'Bearer ${part({'alg': 'none'})}.${part({'exp': exp.millisecondsSinceEpoch ~/ 1000})}.sig';
}

String report(String url, String token) => jsonEncode({'url': url, 'name': 'Authorization', 'value': token});

/// Stands in for the hidden browser: does what [behave] says when the page "loads".
class _FakeBrowser implements HiddenBrowser {
  _FakeBrowser(this.behave);
  final void Function(void Function(String) send)? behave;
  var loads = 0;
  Uri? lastUrl;
  Object? failWith;

  @override
  Future<void> load(Uri url, {required String userAgent, required String script, required void Function(String) onMessage, required bool Function() isDone, required Duration timeout}) async {
    loads++;
    lastUrl = url;
    if (failWith != null) throw failWith!;
    expect(script, captureScript);
    behave?.call(onMessage);
    final end = DateTime.now().add(timeout);
    while (!isDone() && DateTime.now().isBefore(end)) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }
}

void main() {
  const site = 'https://www.wuxiaworld.com/';
  final api = Uri.parse('https://api2.wuxiaworld.com/x');
  late AppDatabase db;
  late SessionStore sessions;
  late DateTime now;

  setUp(() async {
    db = AppDatabase.memory();
    now = DateTime.now().toUtc();
    sessions = SessionStore(db.pluginDataDao, clock: () => now);
    addTearDown(db.close);
  });

  Future<void> login(DateTime expires) => sessions.capture(pluginId: 'ww', siteUrl: site, requestUrl: api, header: 'Authorization', value: jwt(expires));

  SessionRenewer renewer(HiddenBrowser b, {Duration timeout = const Duration(seconds: 2)}) =>
      SessionRenewer(sessions: sessions, siteOf: (_) async => site, userAgent: () => 'UA', log: AppLog(), browser: b, timeout: timeout);

  group('SessionRenewer', () {
    test('a fresh login, or none, loads nothing', () async {
      final b = _FakeBrowser(null);
      expect(await renewer(b).renewIfNeeded('ww'), isTrue, reason: 'never logged in');
      await login(now.add(const Duration(days: 20)));
      expect(await renewer(b).renewIfNeeded('ww'), isTrue);
      expect(b.loads, 0);
    });

    test('an expired login is renewed by loading the site, and the new token is saved', () async {
      await login(now.subtract(const Duration(days: 1)));
      final fresh = jwt(now.add(const Duration(days: 30)));
      final b = _FakeBrowser((send) => send(report(api.toString(), fresh)));
      expect(await renewer(b).renewIfNeeded('ww'), isTrue);
      expect(b.lastUrl.toString(), site);
      expect(await sessions.headersFor('ww', api), {'authorization': fresh});
    });

    test('the site reporting the same expired token, or a header from elsewhere, is not a renewal', () async {
      final old = now.subtract(const Duration(days: 1));
      await login(old);
      final b = _FakeBrowser((send) {
        send(report(api.toString(), jwt(old)));
        send(report('https://tracker.example/x', jwt(now.add(const Duration(days: 30)))));
        send('not json');
      });
      expect(await renewer(b, timeout: const Duration(milliseconds: 200)).renewIfNeeded('ww'), isFalse);
      expect(await sessions.headersFor('ww', api), isEmpty);
    });

    test('a site that never reports anything (its refresh token ran out) times out as not renewed', () async {
      await login(now.subtract(const Duration(days: 1)));
      final b = _FakeBrowser(null);
      final started = DateTime.now();
      expect(await renewer(b, timeout: const Duration(milliseconds: 150)).renewIfNeeded('ww'), isFalse);
      expect(DateTime.now().difference(started), lessThan(const Duration(seconds: 2)));
    });

    test('a browser that cannot start (no offscreen support) is reported as not renewed, not thrown', () async {
      await login(now.subtract(const Duration(days: 1)));
      final b = _FakeBrowser(null)..failWith = UnsupportedError('no offscreen webview');
      expect(await renewer(b).renewIfNeeded('ww'), isFalse);
    });

    test('two asks at once share one load', () async {
      await login(now.subtract(const Duration(days: 1)));
      final fresh = jwt(now.add(const Duration(days: 30)));
      final b = _FakeBrowser((send) => send(report(api.toString(), fresh)));
      final r = renewer(b);
      final both = await Future.wait([r.renewIfNeeded('ww'), r.renewIfNeeded('ww')]);
      expect(both, [true, true]);
      expect(b.loads, 1);
    });
  });

  group('library update', () {
    Future<LibraryUpdater> updater(List<String> prepared, {Future<void> Function(String)? prepare, bool online = true}) async {
      await db.sourcesDao.savePlugin(pluginId: 'ww', name: 'WW', version: '1', code: '');
      await db.sourcesDao.savePlugin(pluginId: 'anf', name: 'ANF', version: '1', code: '');
      for (final (pluginId, path) in [('ww', '/a'), ('ww', '/b'), ('anf', '/c')]) {
        final id = await db.libraryDao.upsertNovel(NovelInput(pluginId: pluginId, path: path, name: path));
        await db.libraryDao.setInLibrary(id, true);
      }
      return LibraryUpdater(
        db: db,
        log: AppLog(),
        isOnline: () => online,
        refresh: (plugin, path) async => (id: path, newChapters: 0, newPaths: const <String>[]),
        prepareSource: (id) async {
          prepared.add(id);
          if (prepare != null) await prepare(id);
        },
      );
    }

    test('each source is prepared once, before its novels are checked', () async {
      final prepared = <String>[];
      final u = await updater(prepared);
      final r = await u.run(const UpdateSettings(skipNotStarted: false));
      expect(prepared..sort(), ['anf', 'ww'], reason: 'one each, though ww has two novels');
      expect(r!.checked, 3);
      u.dispose();
    });

    test('a source that cannot be prepared is still checked', () async {
      final prepared = <String>[];
      final u = await updater(prepared, prepare: (id) async => throw StateError('no browser'));
      final r = await u.run(const UpdateSettings(skipNotStarted: false));
      expect(r!.checked, 3);
      expect(r.failed, 0);
      u.dispose();
    });

    test('offline, only local novels are checked, so no source is prepared', () async {
      final prepared = <String>[];
      final u = await updater(prepared, online: false);
      await u.run(const UpdateSettings(skipNotStarted: false));
      expect(prepared, isEmpty);
      u.dispose();
    });
  });
}
