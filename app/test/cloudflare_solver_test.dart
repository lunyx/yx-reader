import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/core/cloudflare_solver.dart';

/// A stand-in for a Byparr server.
class FakeByparr {
  FakeByparr._(this._server);
  final HttpServer _server;
  String get url => 'http://127.0.0.1:${_server.port}';
  var active = 0, peak = 0, calls = 0;
  Duration delay = Duration.zero;
  Map<String, Object?> Function(Map<String, dynamic> request)? answer;

  static Future<FakeByparr> start() async {
    final s = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final f = FakeByparr._(s);
    s.listen((r) async {
      if (r.uri.path == '/health') {
        r.response
          ..headers.contentType = ContentType.json
          ..write('{"msg":"Byparr is working!","version":"3.0.4"}');
        await r.response.close();
        return;
      }
      f.calls++;
      f.active++;
      if (f.active > f.peak) f.peak = f.active;
      final request = jsonDecode(await utf8.decoder.bind(r).join()) as Map<String, dynamic>;
      await Future<void>.delayed(f.delay);
      final reply = f.answer?.call(request) ??
          {
            'status': 'ok',
            'message': 'Success',
            'solution': {
              'url': request['url'],
              'status': 200,
              'headers': {'content-type': 'application/json', 'content-length': '999', 'x-other': 'y'},
              'response': '<html><head></head><body><pre>{\n  &quot;a&quot;: &quot;x &amp; y&quot;\n}</pre></body></html>',
            },
          };
      r.response
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(reply));
      await r.response.close();
      f.active--;
    });
    return f;
  }

  Future<void> close() => _server.close(force: true);
}

void main() {
  late FakeByparr byparr;
  setUp(() async => byparr = await FakeByparr.start());
  tearDown(() => byparr.close());

  CloudflareSolver solver({String? url, DateTime Function()? now}) =>
      CloudflareSolver(baseUrl: () async => url ?? byparr.url, now: now, requestTimeout: const Duration(seconds: 5));

  test('unwrapBrowserText: a viewer page around JSON or text becomes the original text; real HTML is left alone', () {
    const wrapped = '<html><head><link rel="stylesheet" href="x.css"></head><body><pre>{\n  "a": "&lt;b&gt; &amp; c"\n}</pre></body></html>';
    expect(unwrapBrowserText(wrapped, contentType: 'application/json'), '{\n  "a": "<b> & c"\n}');
    expect(unwrapBrowserText(wrapped, contentType: 'text/html; charset=utf-8'), wrapped, reason: 'a real HTML page');
    expect(unwrapBrowserText(wrapped), wrapped, reason: 'type unknown: leave it');
    expect(unwrapBrowserText('plain', contentType: 'application/json'), 'plain');
  });

  test('a solved page comes back as a response: status, unwrapped JSON body, headers without the stale length', () async {
    final r = await solver().solve(Uri.parse('https://site.example/api?q=1'));
    expect(r!.status, 200);
    expect(utf8.decode(r.body), '{\n  "a": "x & y"\n}');
    expect(r.headers['content-type'], 'application/json');
    expect(r.headers['x-other'], 'y');
    expect(r.headers.containsKey('content-length'), isFalse);
  });

  test('the request asks for a GET of the exact URL', () async {
    Map<String, dynamic>? seen;
    byparr.answer = (req) {
      seen = req;
      return {'status': 'ok', 'solution': {'url': req['url'], 'status': 200, 'headers': {}, 'response': 'x'}};
    };
    await solver().solve(Uri.parse('https://site.example/a?b=c'));
    expect(seen!['cmd'], 'request.get');
    expect(seen!['url'], 'https://site.example/a?b=c');
  });

  test('no address set: nothing is asked', () async {
    final s = CloudflareSolver(baseUrl: () async => '  ');
    expect(await s.solve(Uri.parse('https://x/')), isNull);
    expect(byparr.calls, 0);
  });

  test('the solver reporting an error is thrown with its message', () async {
    byparr.answer = (_) => {'status': 'error', 'message': 'Timeout solving'};
    await expectLater(solver().solve(Uri.parse('https://x/')), throwsA(isA<StateError>().having((e) => e.message, 'message', contains('Timeout solving'))));
  });

  test('unreachable: the failure is thrown once, then it is not tried again until the backoff passes', () async {
    final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = closed.port;
    await closed.close();
    var now = DateTime(2026, 11, 10, 12);
    final s = solver(url: 'http://127.0.0.1:$port', now: () => now);
    await expectLater(s.solve(Uri.parse('https://x/')), throwsA(isA<StateError>()));
    expect(await s.solve(Uri.parse('https://x/')), isNull, reason: 'backing off: no wait for another failure');
    now = now.add(const Duration(seconds: 61));
    await expectLater(s.solve(Uri.parse('https://x/')), throwsA(isA<StateError>()), reason: 'tried again after the backoff');
  });

  test('solves are not limited: several run at once', () async {
    byparr.delay = const Duration(milliseconds: 150);
    final s = solver();
    final results = await Future.wait([for (var i = 0; i < 6; i++) s.solve(Uri.parse('https://x/$i'))]);
    expect(results.every((r) => r != null), isTrue);
    expect(byparr.peak, greaterThan(3), reason: 'no cap of our own');
  });

  test('the test button: the version of a Byparr server, a clear error otherwise', () async {
    expect(await CloudflareSolver.check(byparr.url), 'Byparr 3.0.4');
    expect(await CloudflareSolver.check('${byparr.url}/'), 'Byparr 3.0.4', reason: 'a trailing slash is fine');
    await expectLater(CloudflareSolver.check(''), throwsA(isA<StateError>()));
    final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = closed.port;
    await closed.close();
    await expectLater(CloudflareSolver.check('http://127.0.0.1:$port'), throwsA(isA<StateError>()));
  });

  test('a connection dropped mid-solve counts as unreachable too (the network changed), so the prompt can be skipped', () async {
    // A server that accepts the connection and drops it: the client sees an HttpException, not a SocketException.
    final dropper = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    dropper.listen((socket) => socket.destroy());
    addTearDown(dropper.close);
    final s = solver(url: 'http://127.0.0.1:${dropper.port}');
    await expectLater(s.solve(Uri.parse('https://x/')), throwsA(isA<StateError>().having((e) => e.message, 'message', contains('unreachable'))));
    expect(await s.setButUnreachable, isTrue);
  });

  test('a solver that answers but cannot solve is not unreachable (the web view may still help)', () async {
    byparr.answer = (_) => {'status': 'error', 'message': 'Timeout solving'};
    final s = solver();
    await expectLater(s.solve(Uri.parse('https://x/')), throwsA(isA<StateError>()));
    expect(await s.setButUnreachable, isFalse);
  });

  test('files are not carried: an image reply is not an answer', () async {
    byparr.answer = (req) => {'status': 'ok', 'solution': {'url': req['url'], 'status': 200, 'headers': {'content-type': 'image/jpeg'}, 'response': '<html>viewer</html>'}};
    expect(await solver().solve(Uri.parse('https://x/cover')), isNull);
  });

  test('set but unreachable: true during the backoff only; false when no address is set', () async {
    final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = closed.port;
    await closed.close();
    var now = DateTime(2026, 11, 10, 12);
    final s = solver(url: 'http://127.0.0.1:$port', now: () => now);
    expect(await s.setButUnreachable, isFalse, reason: 'nothing has failed yet');
    await expectLater(s.solve(Uri.parse('https://x/')), throwsA(isA<StateError>()));
    expect(await s.setButUnreachable, isTrue);
    now = now.add(const Duration(seconds: 61));
    expect(await s.setButUnreachable, isFalse);
    expect(await CloudflareSolver(baseUrl: () async => null).setButUnreachable, isFalse);
  });

  test('settings: an address and the quiet option, quiet by default', () {
    final d = SolverSettings.fromJson(null);
    expect((d.url, d.quietWhenUnreachable), (null, true));
    final s = SolverSettings.fromJson(const SolverSettings(url: 'http://x', quietWhenUnreachable: false).toJson());
    expect((s.url, s.quietWhenUnreachable), ('http://x', false));
    expect(SolverSettings.fromJson({'url': '  '}).url, isNull);
    expect(SolverSettings.fromJson({'url': 'http://x'}).quietWhenUnreachable, isTrue, reason: 'an older value without the option');
  });

  test('addresses are normalized: scheme added, trailing slashes dropped', () {
    expect(CloudflareSolver.normalize('byparr.home.luo.us'), 'http://byparr.home.luo.us');
    expect(CloudflareSolver.normalize(' http://x:8191/// '), 'http://x:8191');
    expect(CloudflareSolver.normalize(''), isNull);
    expect(CloudflareSolver.normalize(null), isNull);
  });

  test('an address that answers with a web page instead of Byparr says which address, the status and the page, not a parse error', () async {
    final proxy = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => proxy.close(force: true));
    proxy.listen((r) async {
      r.response
        ..statusCode = 502
        ..headers.contentType = ContentType.html
        ..write('<html>\n<head><title>502 Bad Gateway</title></head><body><center>nginx</center></body></html>');
      await r.response.close();
    });
    final s = CloudflareSolver(baseUrl: () async => 'http://127.0.0.1:${proxy.port}');
    await expectLater(
      s.solve(Uri.parse('https://example.com/')),
      throwsA(isA<StateError>().having((e) => e.message, 'message', allOf(contains('127.0.0.1:${proxy.port}'), contains('HTTP 502'), contains('text/html'), contains('titled "502 Bad Gateway"'), contains('not Byparr')))),
    );
    expect(await s.setButUnreachable, isFalse, reason: 'it answered: that is a wrong address, not an unreachable one');
  });

  test('the Test button says the same when the address answers with a web page', () async {
    final proxy = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => proxy.close(force: true));
    proxy.listen((r) async {
      r.response
        ..headers.contentType = ContentType.html
        ..write('<html><head><title>Sign in</title></head><body>Please sign in</body></html>');
      await r.response.close();
    });
    await expectLater(
      CloudflareSolver.check('http://127.0.0.1:${proxy.port}'),
      throwsA(isA<StateError>().having((e) => e.message, 'message', allOf(contains('HTTP 200'), contains('titled "Sign in"'), contains('not Byparr')))),
    );
  });

  /// A server that answers [handle] for every request, to stand in for a proxy in front of Byparr.
  Future<HttpServer> proxy(Future<void> Function(HttpRequest r) handle) async {
    final s = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => s.close(force: true));
    s.listen((r) async {
      await handle(r);
      await r.response.close();
    });
    return s;
  }

  group('a proxy that redirects (http to https, 301 to 308)', () {
    test('a solve follows the redirect with the same POST, and remembers where it went', () async {
      var hits = 0;
      final front = await proxy((r) async {
        hits++;
        r.response
          ..statusCode = 308
          ..headers.set('location', '${byparr.url}${r.uri.path}')
          ..headers.contentType = ContentType.html
          ..write('<html><head><title>308 Permanent Redirect</title></head></html>');
      });
      final s = solver(url: 'http://127.0.0.1:${front.port}');
      final first = await s.solve(Uri.parse('https://example.com/a'));
      expect(first!.status, 200);
      expect(byparr.calls, 1);
      expect(hits, 1);
      await s.solve(Uri.parse('https://example.com/b'));
      expect(byparr.calls, 2);
      expect(hits, 1, reason: 'the second solve went straight to where the redirect pointed');
    });

    test('301 and 302 are followed with the POST too (the API has no GET), and a redirect to another host is not followed', () async {
      for (final code in [301, 302, 303]) {
        final front = await proxy((r) async {
          r.response
            ..statusCode = code
            ..headers.set('location', '${byparr.url}/v1');
        });
        expect((await solver(url: 'http://127.0.0.1:${front.port}').solve(Uri.parse('https://example.com/')))!.status, 200, reason: '$code');
      }
      final elsewhere = await proxy((r) async {
        r.response
          ..statusCode = 308
          ..headers.set('location', 'http://localhost:${byparr.url.split(':').last}/v1');
      });
      await expectLater(
        solver(url: 'http://127.0.0.1:${elsewhere.port}').solve(Uri.parse('https://example.com/')),
        throwsA(isA<StateError>().having((e) => e.message, 'message', allOf(contains('redirects to localhost'), contains('Use that address')))),
      );
    });

    test('a redirect loop gives up', () async {
      late HttpServer loop;
      loop = await proxy((r) async {
        r.response
          ..statusCode = 308
          ..headers.set('location', 'http://127.0.0.1:${loop.port}/v1');
      });
      await expectLater(
        solver(url: 'http://127.0.0.1:${loop.port}').solve(Uri.parse('https://example.com/')),
        throwsA(isA<StateError>().having((e) => e.message, 'message', contains('too many times'))),
      );
    });
  });

  group('the test button tries the real request too', () {
    test('a GET that works but a POST that does not (the redirect case) is caught, with what answered', () async {
      final front = await proxy((r) async {
        if (r.method == 'GET') {
          r.response
            ..headers.contentType = ContentType.json
            ..write('{"msg":"Byparr is working!","version":"3.0.4"}');
        } else {
          r.response
            ..statusCode = 404
            ..headers.contentType = ContentType.html
            ..write('<html><head><title>404 Not Found</title></head></html>');
        }
      });
      await expectLater(
        CloudflareSolver.check('http://127.0.0.1:${front.port}'),
        throwsA(isA<StateError>().having((e) => e.message, 'message', allOf(contains('HTTP 404'), contains('titled "404 Not Found"')))),
      );
    });

    test('through a redirect it passes and says which address to use', () async {
      final front = await proxy((r) async {
        r.response
          ..statusCode = 308
          ..headers.set('location', '${byparr.url}${r.uri.path}');
      });
      final result = await CloudflareSolver.check('http://127.0.0.1:${front.port}');
      expect(result, allOf(startsWith('Byparr 3.0.4'), contains('redirects to ${byparr.url}'), contains('use that address')));
    });
  });

  group('when a solve does not come back', () {
    test("Byparr's own reason is shown, whichever field it puts it in", () async {
      byparr.answer = (_) => {'status': 'error', 'message': 'Cloudflare was not solved in time'};
      await expectLater(solver().solve(Uri.parse('https://example.com/')), throwsA(isA<StateError>().having((e) => e.message, 'message', allOf(contains('status "error"'), contains('Cloudflare was not solved in time')))));
      byparr.answer = (_) => {'detail': 'Internal Server Error: browser crashed'};
      await expectLater(solver().solve(Uri.parse('https://example.com/')), throwsA(isA<StateError>().having((e) => e.message, 'message', contains('detail: Internal Server Error: browser crashed'))));
      byparr.answer = (_) => {'unexpected': true};
      await expectLater(solver().solve(Uri.parse('https://example.com/')), throwsA(isA<StateError>().having((e) => e.message, 'message', contains('{"unexpected":true}'))));
    });

    test('the solver is asked to stop before the 60 s a plugin call is allowed', () async {
      Object? asked;
      byparr.answer = (r) {
        asked = r['maxTimeout'];
        return {'status': 'ok', 'solution': {'url': r['url'], 'status': 200, 'headers': {}, 'response': 'x'}};
      };
      await solver().solve(Uri.parse('https://example.com/'));
      expect(asked, 45000);
    });

    test('a connection lost after a long wait is the solve failing, not the solver being out of reach: the prompt stays possible', () async {
      final slowDrop = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(slowDrop.close);
      slowDrop.listen((socket) => Future<void>.delayed(const Duration(milliseconds: 300), socket.destroy));
      final s = CloudflareSolver(baseUrl: () async => 'http://127.0.0.1:${slowDrop.port}', longWait: const Duration(milliseconds: 100));
      await expectLater(s.solve(Uri.parse('https://x/')), throwsA(isA<StateError>().having((e) => e.message, 'message', allOf(startsWith('Solver gave up after'), contains('proxy')))));
      expect(await s.setButUnreachable, isFalse);
    });

    test('no answer within the time allowed, after a long wait, is not "unreachable" either; a quick failure still is', () async {
      final silent = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(silent.close);
      silent.listen((_) {}); // accepts, never answers
      final slow = CloudflareSolver(baseUrl: () async => 'http://127.0.0.1:${silent.port}', requestTimeout: const Duration(milliseconds: 300), longWait: const Duration(milliseconds: 100));
      await expectLater(slow.solve(Uri.parse('https://x/')), throwsA(isA<StateError>().having((e) => e.message, 'message', contains('did not answer within'))));
      expect(await slow.setButUnreachable, isFalse);

      final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = closed.port;
      await closed.close();
      final quick = solver(url: 'http://127.0.0.1:$port');
      await expectLater(quick.solve(Uri.parse('https://x/')), throwsA(isA<StateError>().having((e) => e.message, 'message', contains('unreachable'))));
      expect(await quick.setButUnreachable, isTrue);
    });
  });

  test('the wording for a page without a title, and for an empty answer', () {
    final base = Uri.parse('http://10.0.0.5:8191');
    expect(describeNotByparr(base, 200, 'text/html', '<body>Please sign in</body>'), contains('starting "Please sign in"'));
    expect(describeNotByparr(base, 404, null, ''), allOf(contains('empty'), contains('no content type'), contains('10.0.0.5:8191')));
  });
}
