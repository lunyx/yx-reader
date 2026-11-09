import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

/// Record/replay HTTP for the spike. Records live once, replays after.
class FixtureHttp {
  FixtureHttp(this.dir);
  final Directory dir;
  final client = HttpClient()..userAgent = 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0 Safari/537.36';
  int liveRequests = 0;

  Future<Map<String, Object?>> fetch(String url, String method, Map headers, Uint8List? body) async {
    final key = sha1.convert(utf8.encode('$method $url ') + (body ?? Uint8List(0))).toString().substring(0, 16);
    final meta = File('${dir.path}/$key.json');
    final data = File('${dir.path}/$key.bin');
    if (!meta.existsSync()) {
      liveRequests++;
      final req = await client.openUrl(method, Uri.parse(url));
      headers.forEach((k, v) => req.headers.set(k as String, v as String));
      if (body != null) req.add(body);
      final res = await req.close();
      final bytes = await res.fold<BytesBuilder>(BytesBuilder(), (b, c) => b..add(c)).then((b) => b.takeBytes());
      final h = <String, String>{};
      res.headers.forEach((k, v) => h[k] = v.join(', '));
      dir.createSync(recursive: true);
      data.writeAsBytesSync(bytes);
      meta.writeAsStringSync(jsonEncode({'url': url, 'method': method, 'status': res.statusCode, 'headers': h}));
      await Future.delayed(const Duration(milliseconds: 800)); // be polite
    }
    final m = jsonDecode(meta.readAsStringSync()) as Map<String, dynamic>;
    return {'status': m['status'], 'url': url, 'headers': m['headers'], 'body': data.readAsBytesSync()};
  }
}
