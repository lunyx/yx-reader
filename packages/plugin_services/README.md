# plugin_services

Production [`HostServices`](../plugin_host/lib/src/host/host_services.dart) for the plugin host: what plugins' `fetch`, text decoding and storage actually do in the app.

| Piece | What it does |
|---|---|
| `PluginHttpClient` | `dart:io` HTTP for plugin requests: the app's user agent (unless the plugin sets one), shared `CookieStore`, owned `Accept-Encoding` with gzip/deflate decoding, connections reused only within 2 s of idleness, and a request with no response within 10 s (or a connection dropped before the response) retried once on a fresh connection for safe methods; manual redirects (cookies and session headers re-evaluated per hop; plugin `Authorization`/`Cookie` dropped across hosts, as browsers do), timeouts, `NetworkFailure` for transport errors, Cloudflare challenge detection (`onChallenge`) |
| `HostLimiter` | global (8) and per-host (4) concurrency limits, optional minimum gap per host |
| `CookieStore` / `MemoryCookieStore` | cookie jar interface and an RFC 6265-style in-memory jar. The app's implementation will mirror cookies to and from the WebView. |
| `SessionStore` | session mirroring: auth headers captured in the WebView, stored in the database, replayed only to the exact host they were captured for, only under the plugin's site domain, never over plugin-set headers, not after JWT expiry |
| `decodeText` | non-UTF-8 decoding: GBK/GB2312/GB18030, Big5, Shift-JIS, EUC-JP, EUC-KR (own WHATWG decoder; the `charset` package's is wrong), Windows/ISO code pages. Tested against bytes from the standards. |
| `AppHostServices` | ties it together; plugin storage written behind to the database in batches, with read-your-writes |

Tests: `tool/test.sh` (runs `flutter test` with the JS engine's native library; see the repo-root `tool/flutter_test_with_jsf.sh`). HTTP tests use a local server reachable as `localhost` and `127.0.0.1`, which count as two different hosts.
