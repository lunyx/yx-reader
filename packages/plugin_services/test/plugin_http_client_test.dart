import 'dart:async';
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

  test('a plain 403 or 503 from a site behind Cloudflare is not a challenge, even though its page carries the bot-detection script', () async {
    // Ordinary pages of Cloudflare sites include this script, so it says nothing about a challenge.
    const ordinary = '<html><body>Forbidden<script src="/cdn-cgi/challenge-platform/scripts/jsd/main.js"></script></body></html>';
    for (final status in [403, 503]) {
      server.routes['/plain$status'] = (r) async {
        r.response.statusCode = status;
        r.response.headers.set('server', 'cloudflare');
        r.response.write(ordinary);
      };
      final asked = <Uri>[];
      final logs = <HttpLogEntry>[];
      final c = PluginHttpClient(
        cookies: MemoryCookieStore(),
        userAgent: () => 'UA',
        onChallenge: challenges.add,
        onLog: logs.add,
        solver: (url) async {
          asked.add(url);
          return null;
        },
      );
      addTearDown(c.close);
      final res = await c.send(get(server.url('/plain$status')), pluginId: 'p');
      expect(res.status, status, reason: 'the plugin gets the response as it is');
      expect(challenges, isEmpty, reason: 'nothing to log in to or solve: no prompt');
      expect(asked, isEmpty, reason: 'and the solver is not asked');
      expect(logs.single.note, isNull);
    }
  });

  group('error responses get debug details', () {
    late List<HttpLogEntry> logs;
    late PluginHttpClient c;
    setUp(() {
      logs = [];
      c = PluginHttpClient(cookies: MemoryCookieStore(), userAgent: () => 'UA-STRING', onChallenge: challenges.add, onLog: logs.add);
      addTearDown(c.close);
    });

    test('a 403 behind Cloudflare that is not a challenge says so, with what was sent (names only) and the start of the page', () async {
      server.routes['/blocked'] = (r) async {
        r.response.statusCode = 403;
        r.response.headers.set('server', 'cloudflare');
        r.response.headers.set('cf-ray', 'abc123-IAD');
        r.response.headers.set('content-type', 'text/html');
        r.response.write('<html><head><title>Access denied</title><style>p{}</style></head><body><p>You are   not allowed to <b>see</b> this.</p><script>secret()</script></body></html>');
      };
      await c.send(BridgeRequest(url: server.url('/blocked'), method: 'GET', headers: const {'Authorization': 'Bearer sekrit-token'}), pluginId: 'p');
      final d = logs.single.details!;
      expect(d, contains('server: cloudflare'));
      expect(d, contains('cf-ray: abc123-IAD'));
      expect(d, contains('behind Cloudflare but not treated as a challenge'));
      expect(d, contains('title "Access denied"'));
      expect(d, contains('You are not allowed to see this.'));
      expect(d, isNot(contains('secret()')), reason: 'scripts and styles are dropped');
      expect(d, contains('authorization'), reason: 'the header name was sent');
      expect(d, contains('user-agent'));
      expect(d, isNot(contains('sekrit-token')), reason: 'never values');
      expect(d, isNot(contains('UA-STRING')));
    });

    test('a challenge is labelled as one; other errors (404 JSON, 429) are described too; a success has no details', () async {
      server.routes['/cf'] = (r) async {
        r.response.statusCode = 403;
        r.response.headers.set('cf-mitigated', 'challenge');
        r.response.write('<title>Just a moment...</title>');
      };
      server.routes['/gone'] = (r) async {
        r.response.statusCode = 404;
        r.response.headers.set('content-type', 'application/json');
        r.response.write('{"error":"no such novel"}');
      };
      server.routes['/slow'] = (r) async {
        r.response.statusCode = 429;
        r.response.headers.set('retry-after', '30');
      };
      server.routes['/ok'] = (r) async => r.response.write('fine');
      for (final path in ['/cf', '/gone', '/slow', '/ok']) {
        await c.send(get(server.url(path)), pluginId: 'p');
      }
      expect(logs[0].details, contains('treated as a Cloudflare challenge'));
      expect(logs[0].details, contains('cf-mitigated: challenge'));
      expect(logs[1].details, contains('no such novel'));
      expect(logs[1].details, contains('content-type: application/json'));
      expect(logs[2].details, contains('retry-after: 30'));
      expect(logs[2].details, contains('(empty)'));
      expect(logs[3].details, isNull);
    });
  });

  test('a challenge page without the cf-mitigated header is still recognised by its text', () async {
    server.routes['/a'] = (r) async {
      r.response.statusCode = 403;
      r.response.headers.set('server', 'cloudflare');
      r.response.write('<!DOCTYPE html><title>Just a moment...</title>');
    };
    server.routes['/b'] = (r) async {
      r.response.statusCode = 503;
      r.response.headers.set('server', 'cloudflare');
      r.response.write('<html><head>${' ' * 6000}<script>window._cf_chl_opt = {cvId: "3"};</script></head></html>');
    };
    await client.send(get(server.url('/a')), pluginId: 'p');
    await client.send(get(server.url('/b')), pluginId: 'p');
    expect(challenges, hasLength(2));
  });

  group('Cloudflare solver', () {
    void blocked() => server.routes['/cf'] = (r) async {
          r.response.statusCode = 403;
          r.response.headers.set('cf-mitigated', 'challenge');
          r.response.write('<title>Just a moment...</title>');
        };

    PluginHttpClient withSolver(ChallengeSolver solver, List<HttpLogEntry> logs) => PluginHttpClient(
          cookies: MemoryCookieStore(),
          userAgent: () => 'YxReader-Test/1.0',
          onChallenge: challenges.add,
          onLog: logs.add,
          solver: solver,
        );

    test('a blocked GET is answered by the solver: no challenge is reported', () async {
      blocked();
      final logs = <HttpLogEntry>[];
      final c = withSolver((url) async => BridgeResponse(status: 200, url: url.toString(), body: Uint8List.fromList(utf8.encode('real page'))), logs);
      addTearDown(c.close);
      final res = await c.send(get(server.url('/cf')), pluginId: 'p');
      expect(res.status, 200);
      expect(utf8.decode(res.body), 'real page');
      expect(challenges, isEmpty, reason: 'solved, nothing for the user to do');
      expect(logs.any((l) => l.note == 'answered by the Cloudflare solver'), isTrue);
      expect(logs.first.note, contains('Cloudflare challenge'), reason: 'the challenge itself is logged with its headers');
    });

    test('a retry while a solve of the same page is under way shares it: one solve, both get the answer', () async {
      blocked();
      final gate = Completer<void>();
      var asked = 0;
      final c = withSolver((url) async {
        asked++;
        await gate.future;
        return BridgeResponse(status: 200, url: url.toString(), body: Uint8List.fromList(utf8.encode('real page')));
      }, <HttpLogEntry>[]);
      addTearDown(c.close);
      final first = c.send(get(server.url('/cf')), pluginId: 'p');
      final second = c.send(get(server.url('/cf')), pluginId: 'p');
      await Future<void>.delayed(const Duration(milliseconds: 200));
      gate.complete();
      expect(utf8.decode((await first).body), 'real page');
      expect(utf8.decode((await second).body), 'real page');
      expect(asked, 1, reason: 'one browser tab on the solver, not two');
      // And once it is over, a later ask solves again.
      server.routes['/cf2'] = server.routes['/cf']!;
      await c.send(get(server.url('/cf2')), pluginId: 'p');
      expect(asked, 2);
    });

    test('POST is never sent to the solver; a solver that cannot answer or fails leaves the original response and the challenge', () async {
      blocked();
      var asked = 0;
      final logs = <HttpLogEntry>[];
      final c = withSolver((url) async {
        asked++;
        return null;
      }, logs);
      addTearDown(c.close);
      final post = await c.send(BridgeRequest(url: server.url('/cf'), method: 'POST', headers: const {}, body: Uint8List.fromList([1])), pluginId: 'p');
      expect(post.status, 403);
      expect(asked, 0);
      expect(challenges.length, 1);

      final res = await c.send(get(server.url('/cf')), pluginId: 'p');
      expect(asked, 1);
      expect(res.status, 403, reason: 'the plugin still gets the original response');
      expect(challenges.length, 2);

      final broken = withSolver((url) async => throw StateError('down'), logs);
      addTearDown(broken.close);
      expect((await broken.send(get(server.url('/cf')))).status, 403);
      expect(logs.any((l) => '${l.error}'.contains('solver failed')), isTrue);
    });
  });

  group('Cloudflare solver: remembering hosts and the prompt', () {
    late List<HttpLogEntry> logs;
    var clock = DateTime(2026, 11, 10, 12);
    var asked = <String>[];
    var solverAnswers = true;
    var solverStatus = 200;
    var quiet = false;
    late PluginHttpClient c;

    setUp(() {
      logs = [];
      clock = DateTime(2026, 11, 10, 12);
      asked = [];
      solverAnswers = true;
      solverStatus = 200;
      quiet = false;
      server.routes['/cf'] = (r) async {
        r.response.statusCode = 403;
        r.response.headers.set('cf-mitigated', 'challenge');
        r.response.write('<title>Just a moment...</title>');
      };
      server.routes['/page'] = (r) async => r.response.write('direct');
      c = PluginHttpClient(
        cookies: MemoryCookieStore(),
        userAgent: () => 'x',
        onChallenge: challenges.add,
        onLog: logs.add,
        now: () => clock,
        suppressPrompt: () async => quiet,
        solver: (url) async {
          asked.add(url.path);
          return solverAnswers ? BridgeResponse(status: solverStatus, url: url.toString(), body: Uint8List.fromList(utf8.encode('solved ${url.path}'))) : null;
        },
      );
      addTearDown(c.close);
    });

    test('a host that needed the solver goes straight to it for a while; no direct request in between', () async {
      await c.send(get(server.url('/cf')));
      expect(server.requests.length, 1, reason: 'the first one was blocked directly');
      final second = await c.send(get(server.url('/page')));
      expect(utf8.decode(second.body), 'solved /page');
      expect(server.requests.length, 1, reason: 'the direct request was skipped');
      expect(logs.any((l) => '${l.note}'.contains('host remembered')), isTrue);

      clock = clock.add(const Duration(minutes: 16));
      final later = await c.send(get(server.url('/page')));
      expect(utf8.decode(later.body), 'direct', reason: 'forgotten after a while: asked directly again');
      expect(server.requests.length, 2);
    });

    test('a solver that answered with an error page is not remembered: the next request is asked directly', () async {
      solverStatus = 403;
      await c.send(get(server.url('/cf')));
      final next = await c.send(get(server.url('/page')));
      expect(utf8.decode(next.body), 'direct', reason: 'an error from the solver is no reason to skip the direct request');
      expect(logs.any((l) => '${l.note}'.contains('host remembered')), isFalse);
    });

    test('files the solver cannot carry (images) and POSTs are not sent to it', () async {
      server.routes['/cover.jpg'] = (r) async => r.response.write('bytes');
      await c.send(get(server.url('/cf')));
      final img = await c.send(get(server.url('/cover.jpg')));
      expect(utf8.decode(img.body), 'bytes');
      final post = await c.send(BridgeRequest(url: server.url('/page'), method: 'POST', headers: const {}, body: Uint8List.fromList([1])));
      expect(utf8.decode(post.body), 'direct');
      expect(asked, ['/cf']);
    });

    test('a remembered host whose solver stops answering is asked directly again, and forgotten', () async {
      await c.send(get(server.url('/cf')));
      solverAnswers = false;
      final res = await c.send(get(server.url('/page')));
      expect(utf8.decode(res.body), 'direct');
      await c.send(get(server.url('/page')));
      expect(asked.length, 2, reason: 'once for /cf, once for the remembered try; then forgotten');
    });

    test('an unanswered challenge asks the user, unless the prompt is suppressed (solver set but unreachable)', () async {
      solverAnswers = false;
      await c.send(get(server.url('/cf')), pluginId: 'p');
      expect(challenges.length, 1);
      quiet = true;
      final res = await c.send(get(server.url('/cf')), pluginId: 'p');
      expect(res.status, 403, reason: 'the plugin still gets the blocked response');
      expect(challenges.length, 1, reason: 'no new prompt');
      expect(logs.any((l) => '${l.note}'.contains('prompt skipped')), isTrue);
    });
  });

  test('the log names the cookies sent, never their values', () async {
    server.routes['/login'] = (r) async => r.response.cookies.add(Cookie('cf_clearance', 'secret-value')..path = '/');
    server.routes['/me'] = (r) async => r.response.write('ok');
    final logs = <HttpLogEntry>[];
    final c = PluginHttpClient(cookies: MemoryCookieStore(), userAgent: () => 'x', onLog: logs.add);
    addTearDown(c.close);
    await c.send(get(server.url('/login')));
    await c.send(get(server.url('/me')));
    expect(logs[0].cookieNames, isEmpty);
    expect(logs[1].cookieNames, ['cf_clearance']);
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

  test('cookie text dart:io refuses in a header (curly quotes) is sent percent-encoded', () async {
    // novgo.net's script keeps novel titles in a cookie as raw text (it reaches the jar through the
    // WebView); dart:io refused the header, so every request to the site failed.
    final jar = MemoryCookieStore();
    final c = PluginHttpClient(cookies: jar, userAgent: () => 'x');
    addTearDown(c.close);
    final url = server.url('/check');
    await jar.saveSetCookies(Uri.parse(url), ['history=[{"name":"Emperor\u2019s Domination"}]; Path=/']);
    server.routes['/check'] = (r) async => r.response.write('ok');
    final res = await c.send(get(url));
    expect(res.status, 200);
    expect(server.requests.last.headers['cookie'], 'history=[{"name":"Emperor%E2%80%99s Domination"}]');
  });

  test('headerSafe leaves printable ASCII alone and encodes the rest as UTF-8', () {
    expect(PluginHttpClient.headerSafe('a=b; c="d e,f"\tg%41'), 'a=b; c="d e,f"\tg%41');
    expect(PluginHttpClient.headerSafe('caf\u00e9 \u{1F600}\n'), 'caf%C3%A9 %F0%9F%98%80%0A');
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
    final logs = <HttpLogEntry>[];
    final c = PluginHttpClient(cookies: MemoryCookieStore(), userAgent: () => 'UA', onLog: logs.add);
    addTearDown(c.close);
    await expectLater(
        c.send(BridgeRequest(url: server.url('/flaky-post'), method: 'POST', headers: const {}, body: Uint8List.fromList([1]))),
        throwsA(isA<NetworkFailure>()));
    expect(hits, 1);
    expect(logs, isNotEmpty);
    expect(logs.where((e) => (e.error ?? '').contains('retrying')), isEmpty, reason: 'the log does not claim a retry that never happens');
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

  group('plain user agent after a challenge', () {
    const browser = 'Mozilla/5.0 Chrome/159.0.0.0', plain = 'YxReader/9.9';
    late List<HttpLogEntry> logs;
    late List<Uri> solved;
    late DateTime now;

    // Like Cloudflare on AllNovelFull from a home address: a client claiming Chrome is challenged, an honest one isn't.
    void challengesBrowsers(String path) => server.routes[path] = (r) async {
          if (r.headers.value('user-agent') == browser) {
            r.response.statusCode = 403;
            r.response.headers.set('cf-mitigated', 'challenge');
            r.response.write('<title>Just a moment...</title>');
          } else {
            r.response.write('real page');
          }
        };

    PluginHttpClient make({CookieStore? cookies}) {
      final c = PluginHttpClient(
        cookies: cookies ?? MemoryCookieStore(),
        userAgent: () => browser,
        plainUserAgent: () => plain,
        onChallenge: challenges.add,
        onLog: logs.add,
        solver: (url) async {
          solved.add(url);
          return null;
        },
        now: () => now,
      );
      addTearDown(c.close);
      return c;
    }

    setUp(() {
      logs = [];
      solved = [];
      now = DateTime(2026, 11, 20, 12);
    });

    test('a challenged request is retried with the plain agent; its answer is used, and nothing is prompted or solved', () async {
      challengesBrowsers('/list');
      final res = await make().send(get(server.url('/list')), pluginId: 'p');
      expect(res.status, 200);
      expect(utf8.decode(res.body), 'real page');
      expect(server.requests.map((r) => r.headers['user-agent']), [browser, plain]);
      expect(challenges, isEmpty);
      expect(solved, isEmpty);
      expect(logs.last.note, contains('retried with the app\'s own user agent'));
    });

    test('the host is remembered: later requests send the plain agent straight away, until the memory runs out', () async {
      challengesBrowsers('/list');
      final c = make();
      await c.send(get(server.url('/list')), pluginId: 'p');
      await c.send(get(server.url('/list')), pluginId: 'p');
      expect(server.requests.map((r) => r.headers['user-agent']), [browser, plain, plain]);
      expect(logs.last.note, contains('host remembered'));
      now = now.add(const Duration(hours: 25));
      await c.send(get(server.url('/list')), pluginId: 'p');
      expect(server.requests.skip(3).map((r) => r.headers['user-agent']), [browser, plain], reason: 'forgotten: the browser agent is tried first again');
    });

    test('a remembered host that now challenges the plain agent is retried once with the browser agent; if that works its answer is used, nothing is solved or prompted', () async {
      challengesBrowsers('/list');
      final c = make();
      await c.send(get(server.url('/list')), pluginId: 'p');
      // The site changed: now it is the honest agent that is challenged, and browsers are let through.
      server.routes['/list'] = (r) async {
        if (r.headers.value('user-agent') == plain) {
          r.response.statusCode = 403;
          r.response.headers.set('cf-mitigated', 'challenge');
        } else {
          r.response.write('browser page');
        }
      };
      final res = await c.send(get(server.url('/list')), pluginId: 'p');
      expect(utf8.decode(res.body), 'browser page');
      expect(server.requests.skip(2).map((r) => r.headers['user-agent']), [plain, browser]);
      expect(solved, isEmpty);
      expect(challenges, isEmpty);
      expect(logs.last.note, contains('retried with the browser\'s user agent'));
      await c.send(get(server.url('/list')), pluginId: 'p');
      expect(server.requests.skip(4).map((r) => r.headers['user-agent']), [browser], reason: 'the host was forgotten: browser agent first, and it works');
    });

    test('a remembered host that challenges both agents: both are tried, the solver and prompt follow, and the app\'s agent is left alone for a while', () async {
      challengesBrowsers('/list');
      final c = make();
      await c.send(get(server.url('/list')), pluginId: 'p');
      server.routes['/list'] = (r) async {
        r.response.statusCode = 403;
        r.response.headers.set('cf-mitigated', 'challenge');
      };
      final res = await c.send(get(server.url('/list')), pluginId: 'p');
      expect(res.status, 403);
      expect(server.requests.skip(2).map((r) => r.headers['user-agent']), [plain, browser]);
      expect(solved, hasLength(1));
      expect(challenges, hasLength(1));
      await c.send(get(server.url('/list')), pluginId: 'p');
      expect(server.requests.skip(4).map((r) => r.headers['user-agent']), [browser], reason: 'refused a moment ago: one request, not two');
    });

    test('no retry when the plain agent is challenged too: the solver and prompt follow, and it is not tried again for a while', () async {
      server.routes['/cf'] = (r) async {
        r.response.statusCode = 403;
        r.response.headers.set('cf-mitigated', 'challenge');
      };
      final c = make();
      final res = await c.send(get(server.url('/cf')), pluginId: 'p');
      expect(res.status, 403);
      expect(server.requests.map((r) => r.headers['user-agent']), [browser, plain]);
      expect(solved, hasLength(1));
      expect(challenges, hasLength(1));

      await c.send(get(server.url('/cf')), pluginId: 'p');
      expect(server.requests.skip(2).map((r) => r.headers['user-agent']), [browser], reason: 'the app\'s agent did not help here a moment ago: not a second request each time');

      now = now.add(const Duration(minutes: 16));
      await c.send(get(server.url('/cf')), pluginId: 'p');
      expect(server.requests.skip(3).map((r) => r.headers['user-agent']), [browser, plain], reason: 'tried again once the memory ran out');
    });

    test('when it starts to work after having been refused, it is remembered as working', () async {
      server.routes['/list'] = (r) async {
        r.response.statusCode = 403;
        r.response.headers.set('cf-mitigated', 'challenge');
      };
      final c = make();
      await c.send(get(server.url('/list')), pluginId: 'p'); // both refused
      challengesBrowsers('/list'); // now only the browser agent is
      now = now.add(const Duration(minutes: 16));
      final res = await c.send(get(server.url('/list')), pluginId: 'p');
      expect(utf8.decode(res.body), 'real page');
      await c.send(get(server.url('/list')), pluginId: 'p');
      expect(server.requests.skip(2).map((r) => r.headers['user-agent']), [browser, plain, plain], reason: 'remembered: the app\'s agent goes first now');
    });

    test('no retry when the plugin set its own user agent, or a clearance cookie was sent', () async {
      challengesBrowsers('/list');
      server.routes['/own'] = (r) async {
        r.response.statusCode = 403;
        r.response.headers.set('cf-mitigated', 'challenge');
      };
      final cookies = MemoryCookieStore();
      final c = make(cookies: cookies);
      await c.send(get(server.url('/own'), headers: {'User-Agent': 'PluginUA'}), pluginId: 'p');
      expect(server.requests.single.headers['user-agent'], 'PluginUA');
      await cookies.saveSetCookies(Uri.parse(server.url('/')), ['cf_clearance=x; Path=/']);
      await c.send(get(server.url('/list')), pluginId: 'p');
      expect(server.requests.skip(1).map((r) => r.headers['user-agent']), [browser], reason: 'clearance needs the agent that earned it');
      expect(challenges, hasLength(2));
    });
  });
}
