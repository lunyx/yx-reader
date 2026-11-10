import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_host/plugin_host.dart';
import 'package:plugin_services/plugin_services.dart';

import 'support/test_server.dart';

void main() {
  late TestServer server;
  late PluginHttpClient client;
  late List<CloudflareChallenge> challenges;

  setUp(() async {
    server = await TestServer.start();
    challenges = [];
    client = PluginHttpClient(
      cookies: MemoryCookieStore(),
      userAgent: () => 'YxReader-Test/1.0',
      limiter: HostLimiter(maxPerHost: 2),
      onChallenge: challenges.add,
    );
    addTearDown(() async {
      client.close();
      await server.close();
    });
  });

  BridgeRequest get(String url, {Map<String, String> headers = const {}, bool follow = true}) =>
      BridgeRequest(url: url, method: 'GET', headers: headers, followRedirects: follow);

  test('applies the app UA unless the plugin sets one; owns accept-encoding; decodes gzip', () async {
    server.routes['/gz'] = (r) async {
      r.response.headers.set('content-encoding', 'gzip');
      r.response.add(gzip.encode(utf8.encode('compressed text')));
    };
    final res = await client.send(get(server.url('/gz'), headers: {'accept-encoding': 'br', 'referer': 'https://x/'}));
    expect(utf8.decode(res.body), 'compressed text');
    await client.send(get(server.url('/gz'), headers: {'User-Agent': 'PluginUA'}));
    final [first, second] = server.requests;
    expect(first.headers['user-agent'], 'YxReader-Test/1.0');
    expect(first.headers['accept-encoding'], 'gzip, deflate');
    expect(first.headers['referer'], 'https://x/');
    expect(second.headers['user-agent'], 'PluginUA');
  });

  test('cookies are kept per host and sent back', () async {
    server.routes['/login'] = (r) async => r.response.cookies.add(Cookie('sid', 'abc')..path = '/');
    server.routes['/me'] = (r) async => r.response.write('ok');
    await client.send(get(server.url('/login')));
    await client.send(get(server.url('/me')));
    await client.send(get(server.url('/me', host: '127.0.0.1')));
    expect(server.requests[1].headers['cookie'], 'sid=abc');
    expect(server.requests[2].headers['cookie'], isNull, reason: 'other host');
  });

  test('redirects: final URL, cookies per hop, 303 becomes GET, manual mode, credentials dropped across hosts', () async {
    server.routes['/a'] = (r) async {
      r.response.cookies.add(Cookie('step', '1')..path = '/');
      r.response.redirect(Uri.parse('/b'), status: 302);
    };
    server.routes['/b'] = (r) async => r.response.write('landed');
    final res = await client.send(get(server.url('/a')));
    expect((utf8.decode(res.body), res.url, res.redirected), ('landed', server.url('/b'), true));
    expect(server.requests.last.headers['cookie'], 'step=1');

    server.routes['/post'] = (r) async => r.response.redirect(Uri.parse('/b'), status: 303);
    await client.send(BridgeRequest(url: server.url('/post'), method: 'POST', headers: const {}, body: Uint8List.fromList([1])));
    expect(server.requests.last.method, 'GET');

    final manual = await client.send(get(server.url('/a'), follow: false));
    expect(manual.status, 302);

    server.routes['/cross'] = (r) async => r.response.redirect(Uri.parse(server.url('/b', host: '127.0.0.1')), status: 302);
    await client.send(get(server.url('/cross'), headers: {'authorization': 'Bearer secret'}));
    expect(server.requests.last.host, '127.0.0.1');
    expect(server.requests.last.headers['authorization'], isNull);
  });

  test('a request that never left the device (e.g. failed lookup, refused) is retried, POST included', () async {
    // A port with nothing listening yet: the first attempt is refused.
    final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = probe.port;
    await probe.close();
    HttpServer? late;
    addTearDown(() async => late?.close(force: true));
    final logs = <HttpLogEntry>[];
    final c = PluginHttpClient(
      cookies: MemoryCookieStore(),
      userAgent: () => 'UA',
      notSentRetryDelays: const [Duration(milliseconds: 200), Duration(milliseconds: 200)],
      onLog: (e) async {
        logs.add(e);
        // The network comes back while the client waits to retry.
        if (late == null && (e.error ?? '').contains('retrying')) {
          late = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
          late!.listen((r) async {
            await r.drain<void>();
            r.response.write('ok after ${r.method}');
            await r.response.close();
          });
        }
      },
    );
    addTearDown(c.close);
    final res = await c.send(BridgeRequest(url: 'http://127.0.0.1:$port/x', method: 'POST', headers: const {}, body: Uint8List(3)));
    expect(utf8.decode(res.body), 'ok after POST');
    expect(logs.first.error, contains('retrying in 200 ms'));
  });

  test('gives up after the retries when the host stays unreachable', () async {
    final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = probe.port;
    await probe.close();
    final logs = <HttpLogEntry>[];
    final c = PluginHttpClient(
      cookies: MemoryCookieStore(),
      userAgent: () => 'UA',
      notSentRetryDelays: const [Duration(milliseconds: 10), Duration(milliseconds: 10)],
      onLog: logs.add,
    );
    addTearDown(c.close);
    await expectLater(c.send(BridgeRequest(url: 'http://127.0.0.1:$port/x', method: 'GET', headers: const {})), throwsA(isA<NetworkFailure>()));
    expect(logs.where((e) => (e.error ?? '').contains('retrying')).length, 2);
    expect(logs.length, 3, reason: 'two retries, then the final failure');
  });

  test('per-host concurrency is limited', () async {
    server.routes['/slow'] = (r) async => Future<void>.delayed(const Duration(milliseconds: 150));
    await Future.wait([for (var i = 0; i < 6; i++) client.send(get(server.url('/slow')))]);
    expect(server.maxActive, 2);
  });

  test('Cloudflare challenges are reported; network failures throw', () async {
    server.routes['/cf'] = (r) async {
      r.response.statusCode = 403;
      r.response.headers.set('cf-mitigated', 'challenge');
      r.response.write('<title>Just a moment...</title>');
    };
    final res = await client.send(get(server.url('/cf')), pluginId: 'p');
    expect(res.status, 403, reason: 'the plugin still gets the response');
    expect(challenges.single.pluginId, 'p');

    final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = closed.port;
    await closed.close();
    await expectLater(client.send(get('http://127.0.0.1:$port/')), throwsA(isA<NetworkFailure>()));
  });

  test('cookies with values dart:io rejects still work (quotes, commas, spaces)', () async {
    server.routes['/set'] = (r) async {
      r.response.headers.add('set-cookie', 'weird="a b,c"; Path=/');
      r.response.headers.add('set-cookie', 'plain=1; Path=/; Expires=not a date');
      r.response.headers.add('set-cookie', '=noname');
    };
    server.routes['/check'] = (r) async => r.response.write('ok');
    await client.send(get(server.url('/set')));
    final res = await client.send(get(server.url('/check')));
    expect(res.status, 200);
    expect(server.requests.last.headers['cookie'], allOf(contains('weird=a b,c'), contains('plain=1')));
  });

  test('SetCookie parsing is lenient', () {
    final c = SetCookie.parse('cf_clearance=abc.def-123; Path=/; Domain=.example.com; Max-Age=3600; Secure; HttpOnly')!;
    expect((c.name, c.value, c.domain, c.path, c.maxAge, c.secure), ('cf_clearance', 'abc.def-123', '.example.com', '/', 3600, true));
    expect(SetCookie.parse('novalue'), isNull);
  });

  test('a connection dropped before the response is retried once on a fresh connection', () async {
    var hits = 0;
    server.routes['/flaky'] = (r) async {
      hits++;
      if (hits == 1) {
        // Simulate a dead keep-alive connection: close without any response.
        final socket = await r.response.detachSocket(writeHeaders: false);
        socket.destroy();
        return;
      }
      r.response.write('second try');
    };
    final logs = <HttpLogEntry>[];
    final c = PluginHttpClient(cookies: MemoryCookieStore(), userAgent: () => 'UA', onLog: logs.add);
    addTearDown(c.close);
    final res = await c.send(get(server.url('/flaky')));
    expect(utf8.decode(res.body), 'second try');
    expect(hits, 2);
    expect(logs.first.error, contains('retrying'));
    expect(logs.last.status, 200);
  });

  test('POSTs are not retried after a dropped connection', () async {
    var hits = 0;
    server.routes['/flaky-post'] = (r) async {
      hits++;
      final socket = await r.response.detachSocket(writeHeaders: false);
      socket.destroy();
    };
    await expectLater(
        client.send(BridgeRequest(url: server.url('/flaky-post'), method: 'POST', headers: const {}, body: Uint8List.fromList([1]))),
        throwsA(isA<NetworkFailure>()));
    expect(hits, 1);
  });

  test('a request with no response within the first-byte timeout is retried on a fresh connection', () async {
    var hits = 0;
    server.routes['/hang-once'] = (r) async {
      hits++;
      if (hits == 1) await Future<void>.delayed(const Duration(seconds: 2)); // hangs past the timeout
      r.response.write('ok');
    };
    final logs = <HttpLogEntry>[];
    final c = PluginHttpClient(
        cookies: MemoryCookieStore(), userAgent: () => 'UA', firstByteTimeout: const Duration(milliseconds: 500), onLog: logs.add);
    addTearDown(c.close);
    final res = await c.send(get(server.url('/hang-once')));
    expect(utf8.decode(res.body), 'ok');
    expect(hits, 2);
    expect(logs.first.error, allOf(contains('No response'), contains('retrying')));
  });

  test('resetConnections keeps working for new and in-flight requests', () async {
    server.routes['/slow-ok'] = (r) async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      r.response.write('done');
    };
    server.routes['/fast'] = (r) async => r.response.write('fast');
    final inFlight = client.send(get(server.url('/slow-ok')));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    client.resetConnections();
    expect(utf8.decode((await client.send(get(server.url('/fast')))).body), 'fast');
    expect(utf8.decode((await inFlight).body), 'done');
  });
}
