import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_services/plugin_services.dart';
import 'package:storage/storage.dart';
import 'package:yx_reader/core/app_log.dart';
import 'package:yx_reader/core/services.dart';
import 'package:yx_reader/novel/image_store.dart';
import 'package:yx_reader/settings/app_settings.dart';

final _png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52, 0, 0, 0, 2, 0, 0, 0, 4, ...List.filled(500, 3)]);

void main() {
  late HttpServer server;
  late Directory dir;
  late AppDatabase db;
  late PluginHttpClient http;
  late String novel;
  final hits = <String>[];

  setUp(() async {
    hits.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((r) async {
      hits.add(r.uri.path);
      await r.drain<void>();
      if (r.uri.path.startsWith('/missing')) {
        r.response.statusCode = 404;
      } else {
        r.response
          ..headers.contentType = ContentType('image', 'png')
          ..add(_png);
      }
      await r.response.close();
    });
    dir = await Directory.systemTemp.createTemp('yx_images');
    db = AppDatabase.memory();
    http = PluginHttpClient(cookies: MemoryCookieStore(), userAgent: () => 'UA');
    novel = await db.libraryDao.upsertNovel(const NovelInput(pluginId: 'p', path: '/n', name: 'N'));
  });
  tearDown(() async {
    http.close();
    await server.close(force: true);
    await db.close();
    await dir.delete(recursive: true);
  });

  ImageStore store() => ImageStore(db: db, dir: Directory('${dir.path}/images'), http: http, log: AppLog());
  String url(String name) => 'http://127.0.0.1:${server.port}/$name.png';

  test('an image is fetched once and kept in memory; one that cannot be fetched is null', () async {
    final s = store();
    expect(await s.load(url('a')), _png);
    expect(await s.load(url('a')), _png);
    expect(hits, ['/a.png']);
    expect(await s.load('http://127.0.0.1:${server.port}/missing.png'), isNull);
  });

  test('saving a chapter keeps its images as files, shared between chapters; they are read from disk after a restart', () async {
    final s = store();
    expect(await s.saveFor(novel, '/c1', [url('a'), url('b'), url('a')]), 2, reason: 'a duplicate in one chapter counts once');
    expect(await s.saveFor(novel, '/c2', [url('a')]), 1);
    expect(hits.where((h) => h == '/a.png'), hasLength(1), reason: 'the second chapter reuses the saved image');
    expect(await db.downloadsDao.imageBytes(), _png.length * 2);
    expect(Directory('${dir.path}/images').listSync(), hasLength(2));

    final restarted = store(); // nothing in memory
    expect(await restarted.load(url('a')), _png);
    expect(hits.where((h) => h == '/a.png'), hasLength(1), reason: 'served from the saved file');
  });

  test('a missing image is skipped when saving, not an error', () async {
    final s = store();
    expect(await s.saveFor(novel, '/c1', [url('a'), 'http://127.0.0.1:${server.port}/missing.png']), 1);
  });

  test('sweep deletes images only when no saved chapter uses them', () async {
    final s = store();
    await s.saveFor(novel, '/c1', [url('a'), url('b')]);
    await s.saveFor(novel, '/c2', [url('a')]);
    await db.downloadsDao.removeDownloads(novel, ['/c1']);
    expect(await s.sweep(), 1, reason: 'b was only in the first chapter');
    expect(Directory('${dir.path}/images').listSync(), hasLength(1));
    await db.downloadsDao.removeDownloads(novel, ['/c2']);
    expect(await s.sweep(), 1);
    expect(Directory('${dir.path}/images').listSync(), isEmpty);
    expect(await db.downloadsDao.imageBytes(), 0);
  });

  test('cleanup removes stray files and entries whose file is gone, and leaves a fresh save alone', () async {
    final s = store();
    await s.saveFor(novel, '/c1', [url('a'), url('b')]);
    File('${dir.path}/images/stray').writeAsBytesSync([1]);
    final files = Directory('${dir.path}/images').listSync().whereType<File>().toList();
    final saved = files.firstWhere((f) => !f.path.endsWith('stray'));
    saved.deleteSync(); // an entry whose file is gone

    var r = await s.cleanStray(); // default 10 minutes: the stray file is too new to touch
    expect((r.files, r.entries), (0, 1));
    r = await s.cleanStray(minAge: Duration.zero);
    expect((r.files, r.entries), (1, 0));
  });

  test("a local book's image comes from the Local source", () async {
    final s = store()..bookImageBytes = (ref) async => Uint8List.fromList([9, 9, 9]);
    expect(await s.load('epub-image:Book/Vol 1.epub|OEBPS/a.png'), [9, 9, 9]);
    expect(hits, isEmpty);
  });

  group('with the app', () {
    late AppServices services;
    late Directory data;
    setUp(() async {
      data = await Directory.systemTemp.createTemp('yx_images_app');
      services = await AppServices.create(db: AppDatabase.memory(), dataDir: data, cookies: MemoryCookieStore(), scheduleCleanup: false);
      services.images.bookImageBytes = (_) async => _png;
    });
    tearDown(() async {
      await services.dispose();
      await data.delete(recursive: true);
    });

    const ref = 'epub-image:Book/Vol 1.epub|OEBPS/a.png';
    String html() => '<p>text</p><img src="$ref" width="2" height="4">';

    test('downloading a chapter saves its images; deleting it removes them (and the storage screen counts them)', () async {
      final id = await services.db.libraryDao.upsertNovel(const NovelInput(pluginId: 'local', path: 'Book', name: 'Book'));
      await services.novels.saveChapter(id, '/c1', html(), DownloadOrigin.manual, imagesNow: true);
      expect((await services.storage.usage()).imageBytes, _png.length);
      expect((await services.db.downloadsDao.usageByNovel()).single.bytes, greaterThan(_png.length), reason: 'the novel total includes its images');
      await services.novels.deleteDownloads(id, ['/c1']);
      expect((await services.storage.usage()).imageBytes, 0);
    });

    test('with images hidden nothing is fetched or saved', () async {
      await services.db.settingsDao.setSetting(readerSettingsKey, const ReaderSettings(imageMode: ImageMode.hide).toJson());
      final id = await services.db.libraryDao.upsertNovel(const NovelInput(pluginId: 'local', path: 'Book', name: 'Book'));
      await services.novels.saveChapter(id, '/c1', html(), DownloadOrigin.manual, imagesNow: true);
      expect((await services.storage.usage()).imageBytes, 0);
    });

    test('a chapter saved as you read keeps its images too (in the background)', () async {
      final id = await services.db.libraryDao.upsertNovel(const NovelInput(pluginId: 'local', path: 'Book', name: 'Book'));
      await services.novels.saveChapter(id, '/c1', html(), DownloadOrigin.read);
      for (var i = 0; i < 40 && (await services.storage.usage()).imageBytes == 0; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
      expect((await services.storage.usage()).imageBytes, _png.length);
    });
  });

  test('image setting: always by default, remembered as a name', () {
    expect(const ReaderSettings().imageMode, ImageMode.always);
    expect(ReaderSettings.fromJson(const ReaderSettings(imageMode: ImageMode.link).toJson()).imageMode, ImageMode.link);
    expect(ReaderSettings.fromJson({'imageMode': 'nonsense'}).imageMode, ImageMode.always);
  });
}
