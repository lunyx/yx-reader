import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_services/plugin_services.dart';
import 'package:yx_reader/core/cover_cache.dart';

void main() {
  test('downloads once with plugin headers, then serves from disk (also after restart); trims LRU', () async {
    final png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0, ...List.filled(2000, 1)]);
    var hits = 0;
    String? referer;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((r) async {
      hits++;
      referer = r.headers.value('referer');
      await r.drain<void>();
      r.response
        ..headers.contentType = ContentType('image', 'png')
        ..add(png);
      await r.response.close();
    });
    final dir = await Directory.systemTemp.createTemp('covers');
    final http = PluginHttpClient(cookies: MemoryCookieStore(), userAgent: () => 'UA');
    addTearDown(() async {
      http.close();
      await server.close(force: true);
      await dir.delete(recursive: true);
    });
    final url = 'http://127.0.0.1:${server.port}/cover.png';

    final cache = CoverCache(dir: dir, http: http);
    await cache.warm();
    expect(cache.cachedSync(url), isNull);
    final results = await Future.wait([cache.get(url, headers: {'Referer': 'https://site/'}), cache.get(url)]);
    expect(hits, 1, reason: 'concurrent requests share one download');
    expect(referer, 'https://site/');
    expect(await results[0]!.readAsBytes(), png);

    final restarted = CoverCache(dir: dir, http: http);
    await restarted.warm();
    expect(restarted.cachedSync(url), isNotNull, reason: 'available on the first frame after a restart');
    await restarted.get(url);
    expect(hits, 1);

    final small = CoverCache(dir: dir, http: http, maxBytes: 100);
    await small.warm();
    await small.trim();
    expect(small.cachedSync(url), isNull);
  });
}
