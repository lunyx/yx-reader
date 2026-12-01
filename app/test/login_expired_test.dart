// When a source's saved login has run out: what you are told, and where.
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_services/plugin_services.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/keep_alive.dart';
import 'package:yx_reader/core/login.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/novel/novel_screen.dart';
import 'package:yx_reader/reader/reader_screen.dart';

String jwt(DateTime exp) {
  String part(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  return 'Bearer ${part({'alg': 'none'})}.${part({'exp': exp.millisecondsSinceEpoch ~/ 1000})}.sig';
}

class _Notifications extends NoKeepAlive {
  final sent = <({int id, String title, String text, String? route})>[];
  @override
  Future<void> notifyFinished({required int id, required String title, required String text, String? route}) async =>
      sent.add((id: id, title: title, text: text, route: route));
}

const site = 'https://www.wuxiaworld.com/';
final api = Uri.parse('https://api2.wuxiaworld.com/x');

void main() {
  late AppServices services;
  late Directory dir;
  late String novelId;
  final notifications = _Notifications();

  Future<void> settle(WidgetTester tester, [int rounds = 10]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// A Wuxia World novel with [names] as its chapters (saved, so no source is needed), and a saved login
  /// that expires [login] from now (null: no login).
  Future<void> setUp0(WidgetTester tester, {Duration? login, List<String> names = const ['Chapter 1', 'Chapter 2 🔒']}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    notifications.sent.clear();
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('yx_login');
      services = await AppServices.create(db: AppDatabase.memory(), dataDir: dir, cookies: MemoryCookieStore(), scheduleCleanup: false, keepAlive: notifications);
      await services.db.sourcesDao.savePlugin(pluginId: 'ww', name: 'Wuxia World', version: '1', code: '', site: site);
      novelId = await services.db.libraryDao.upsertNovel(const NovelInput(pluginId: 'ww', path: '/n', name: 'N'));
      await services.db.libraryDao.replaceChapters(novelId, [
        for (var i = 0; i < names.length; i++) ChapterInput(path: '/c/$i', name: names[i], position: i),
      ]);
      for (var i = 0; i < names.length; i++) {
        await services.novels.saveChapter(novelId, '/c/$i', '<p>Text of chapter $i. ${'More words. ' * 40}</p>', DownloadOrigin.manual);
      }
      if (login != null) {
        await services.sessions.capture(pluginId: 'ww', siteUrl: site, requestUrl: api, header: 'Authorization', value: jwt(DateTime.now().toUtc().add(login)));
      }
    });
  }

  Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(ProviderScope(overrides: [servicesProvider.overrideWithValue(services)], child: MaterialApp(home: screen)));
    await settle(tester, 14);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 5);
    await tester.runAsync(() async {
      await services.dispose();
      await dir.delete(recursive: true);
    });
    await tester.pump();
  }

  group('novel screen', () {
    testWidgets('an expired login with locked chapters: one banner for the novel, with a Log in button', (tester) async {
      await setUp0(tester, login: const Duration(days: -1));
      await pumpScreen(tester, const NovelScreen(pluginId: 'ww', path: '/n'));
      expect(find.byKey(const ValueKey('login-banner')), findsOneWidget);
      expect(find.textContaining('Your Wuxia World login has expired'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Log in'), findsOneWidget);
      await close(tester);
    });

    testWidgets('no banner when the login is good, when there is none, or when nothing is locked', (tester) async {
      await setUp0(tester, login: const Duration(days: 20));
      await pumpScreen(tester, const NovelScreen(pluginId: 'ww', path: '/n'));
      expect(find.byKey(const ValueKey('login-banner')), findsNothing, reason: 'login is good');
      await close(tester);

      await setUp0(tester);
      await pumpScreen(tester, const NovelScreen(pluginId: 'ww', path: '/n'));
      expect(find.byKey(const ValueKey('login-banner')), findsNothing, reason: 'never logged in');
      await close(tester);

      await setUp0(tester, login: const Duration(days: -1), names: ['Chapter 1', 'Chapter 2']);
      await pumpScreen(tester, const NovelScreen(pluginId: 'ww', path: '/n'));
      expect(find.byKey(const ValueKey('login-banner')), findsNothing, reason: 'no locked chapters');
      await close(tester);
    });

    testWidgets('the banner goes away by itself when a fresh login is saved', (tester) async {
      await setUp0(tester, login: const Duration(days: -1));
      await pumpScreen(tester, const NovelScreen(pluginId: 'ww', path: '/n'));
      expect(find.byKey(const ValueKey('login-banner')), findsOneWidget);
      await tester.runAsync(() => services.sessions.capture(
          pluginId: 'ww', siteUrl: site, requestUrl: api, header: 'Authorization', value: jwt(DateTime.now().toUtc().add(const Duration(days: 30)))));
      await settle(tester, 6);
      expect(find.byKey(const ValueKey('login-banner')), findsNothing);
      await close(tester);
    });

    testWidgets('a locked chapter\'s menu says to log in again when the login has expired', (tester) async {
      await setUp0(tester, login: const Duration(days: -1));
      await pumpScreen(tester, const NovelScreen(pluginId: 'ww', path: '/n'));
      await tester.longPress(find.textContaining('Chapter 2'));
      await settle(tester, 4);
      expect(find.text('Your login has expired: log in again to unlock it'), findsOneWidget);
      await close(tester);
    });
  });

  group('reader', () {
    testWidgets('a locked chapter says it is only a preview because the login expired, with a Log in button', (tester) async {
      await setUp0(tester, login: const Duration(days: -1));
      await pumpScreen(tester, ReaderScreen(novelId: novelId, chapterPath: '/c/1'));
      expect(find.byKey(const ValueKey('login-card')), findsOneWidget);
      expect(find.text('Preview only: your login has expired.'), findsOneWidget);
      await close(tester);
    });

    testWidgets('no card for an unlocked chapter, or when the login is good', (tester) async {
      await setUp0(tester, login: const Duration(days: -1));
      await pumpScreen(tester, ReaderScreen(novelId: novelId, chapterPath: '/c/0'));
      expect(find.byKey(const ValueKey('login-card')), findsNothing, reason: 'chapter 1 is not locked');
      await close(tester);

      await setUp0(tester, login: const Duration(days: 20));
      await pumpScreen(tester, ReaderScreen(novelId: novelId, chapterPath: '/c/1'));
      expect(find.byKey(const ValueKey('login-card')), findsNothing, reason: 'login is good');
      await close(tester);
    });
  });

  group('Sources list line', () {
    Future<void> line(WidgetTester tester) => pumpScreen(tester, const Scaffold(body: SourceLoginLine(pluginId: 'ww')));

    testWidgets('logged in, until a date; or expired, with Log in; or nothing', (tester) async {
      await setUp0(tester, login: const Duration(days: 20));
      await line(tester);
      expect(find.textContaining('Logged in, until'), findsOneWidget);
      expect(find.text('Log in'), findsNothing);
      await close(tester);

      await setUp0(tester, login: const Duration(days: -1));
      await line(tester);
      expect(find.text('Login expired'), findsOneWidget);
      expect(find.text('Log in'), findsOneWidget);
      await close(tester);

      await setUp0(tester);
      await line(tester);
      expect(find.textContaining('Logged in'), findsNothing);
      expect(find.textContaining('expired'), findsNothing);
      await close(tester);
    });
  });

  group('LoginNotifier', () {
    late AppDatabase db;
    late SessionStore sessions;
    late LoginNotifier notifier;
    final sent = _Notifications();

    setUp(() async {
      db = AppDatabase.memory();
      sessions = SessionStore(db.pluginDataDao);
      sent.sent.clear();
      notifier = LoginNotifier(db: db, sessions: sessions, keepAlive: sent);
      await db.sourcesDao.savePlugin(pluginId: 'ww', name: 'Wuxia World', version: '1', code: '', site: site);
      addTearDown(db.close);
    });

    Future<void> saveLogin(Duration fromNow) =>
        sessions.capture(pluginId: 'ww', siteUrl: site, requestUrl: api, header: 'Authorization', value: jwt(DateTime.now().toUtc().add(fromNow)));

    test('an expired login is a notification that opens the site, once; not again at the next check', () async {
      await saveLogin(const Duration(days: -1));
      await notifier.expired('ww');
      await notifier.expired('ww');
      expect(sent.sent, hasLength(1));
      expect(sent.sent.single.title, 'Wuxia World: login expired');
      expect(sent.sent.single.text, contains('Tap to log in'));
      expect(sent.sent.single.route, '/webview?url=${Uri.encodeQueryComponent(site)}&plugin=ww');
    });

    test('after logging in again and expiring again it says so again', () async {
      await saveLogin(const Duration(days: -2));
      await notifier.expired('ww');
      await saveLogin(const Duration(days: 30)); // logged in again
      await notifier.expired('ww');
      expect(sent.sent, hasLength(1), reason: 'the login is good now');
      await saveLogin(const Duration(days: -1)); // a later login that has also run out
      await notifier.expired('ww');
      expect(sent.sent, hasLength(2));
    });

    test('nothing for a good login, for none, or for a source that is not installed', () async {
      await notifier.expired('ww');
      await saveLogin(const Duration(days: 20));
      await notifier.expired('ww');
      await sessions.capture(pluginId: 'gone', siteUrl: site, requestUrl: api, header: 'Authorization', value: jwt(DateTime.now().toUtc().subtract(const Duration(days: 1))));
      await notifier.expired('gone');
      expect(sent.sent, isEmpty);
    });
  });

  group('NovelService', () {
    testWidgets('a login that ran out is dealt with before the source is fetched from: on refresh and on opening a chapter', (tester) async {
      await setUp0(tester, names: ['Chapter 1', 'Chapter 2']);
      final asked = <String>[];
      services.novels.prepareSource = (id) async {
        asked.add(id);
        return false;
      };
      final novel = (await tester.runAsync(() => services.db.libraryDao.novelById(novelId)))!;
      // The source isn't installed, so both fail: the point is that the login was looked at first.
      await tester.runAsync(() async {
        await services.novels.refreshAndCount('ww', '/n').then<void>((_) {}, onError: (Object _) {});
        await services.db.libraryDao.upsertNovel(const NovelInput(pluginId: 'ww', path: '/n', name: 'N')); // unchanged
      });
      expect(asked, ['ww']);
      asked.clear();
      await tester.runAsync(() => services.novels.chapterHtml(novel, '/c/0')); // saved: no source needed, nothing asked
      expect(asked, isEmpty);
      await tester.runAsync(() => services.novels.chapterHtml(novel, '/c/new').then<void>((_) {}, onError: (Object _) {}));
      expect(asked, ['ww']);
      await close(tester);
    });
  });
}
