# Plugin host

> **Status:** the JS engine is **decided: [`jsf`](https://pub.dev/packages/jsf)**, behind our own adapter (user, Nov 9 2026; see the [evaluation](../evaluations/js-engine.md)). The design below is **implemented**: `packages/plugin_host`, plus production host services in `packages/plugin_services`. The WebView-backed cookie store comes with the app.

Runs LNReader's JavaScript plugins unchanged and exposes them to the rest of the app as a typed Dart API. The rest of the app never touches JS.

## Requirements

- Run published LNReader plugin builds unchanged, with the module surface they `require` (see [plugin contract](#plugin-contract)).
- All I/O happens in Dart: network (shared cookie jar, [session mirroring](../priority-plugins.md#proposal-session-mirroring), user agent, rate limits), plugin storage, captured web storage. Plugins get no other capabilities.
- Never block the UI isolate. Survive misbehaving plugins: runaway loops, memory blow-ups, hung requests, malformed output.
- The engine can be swapped by rewriting one small adapter.
- Testable without the network or a device.

## Layers

```
 app (UI, library, downloads, updates…)
        │  typed Dart API: PluginHost
 ┌──────▼───────────────────────────────────────────────┐
 │ PluginHost         lifecycle, routing, timeouts,      │  main isolate
 │                    output validation → Dart models    │
 │ HostServices       HttpClient, PluginStorage,         │
 │                    WebStorageStore (interfaces)       │
 └──────┬───────────────────────────────────────────────┘
        │  isolate messages (JSON + bytes)
 ┌──────▼───────────────────────────────────────────────┐
 │ Plugin worker      one per isolate; one JS runtime    │  plugin isolate
 │                    per loaded plugin                  │
 │ JS side            libs bundle (cheerio, htmlparser2, │
 │                    dayjs, protobufjs, noble AES…),    │
 │                    host prelude (@libs/*, fetch,      │
 │                    URL, TextDecoder…), plugin code    │
 │ JsEngine ◄──────── JsfEngine adapter (only file that  │
 │                    imports jsf)                       │
 └───────────────────────────────────────────────────────┘
```

### 1. `JsEngine`: the swap point

A deliberately narrow interface. Only strings and bytes cross it, never general JS values, so any QuickJS binding can implement it in a few hundred lines.

```dart
abstract interface class JsEngine {
  /// Runs a script (libs bundle, prelude, plugin code).
  void evaluate(String source, {required String name});

  /// Evaluates an expression that may return a Promise and resolves with
  /// the result serialized by JSON.stringify inside JS.
  Future<String> evaluateJson(String expression);

  void dispose();
}

/// The only way JS reaches Dart: `__host(op, json, bytes)` returns a Promise.
typedef HostCall = Future<HostReply> Function(
    String op, String jsonArgs, Uint8List? bytes);

final class JsEngineOptions {
  final int memoryLimitBytes;  // default 1 GB: a safety net, see below
  final Duration syncTimeout;  // max uninterrupted JS execution, default 10 s
  final HostCall onHostCall;
  final void Function(String level, String message) onConsole;
}
```

**Memory cap** (user, Nov 10 2026). Each plugin's engine has a heap cap, so a runaway plugin fails with "out of memory" and its engine is recycled. Without a cap, Android would kill the whole app. The cap is a safety net, not a budget, so it's 1 GB:
- Wuxia World's chapter list for a 7,000-chapter novel needs about 40 MB logged out, and went over the original 128 MB logged in.
- A call that runs out of memory is retried once on a fresh engine before failing.

`JsfEngine` implements it with jsf. It stays private to the package (under `lib/src`, not exported). Code never names it: everything depends on `JsEngine` and gets instances from one factory:

```dart
typedef JsEngineFactory = JsEngine Function(JsEngineOptions options);

// lib/src/engine/default_engine.dart: the only line that picks the engine.
const JsEngineFactory defaultJsEngineFactory = JsfEngine.new;
```

`PluginHost` takes a `JsEngineFactory` (defaulting to that one), so tests can inject a fake engine. Changing engines means adding a new adapter file and editing that one line; no imports change elsewhere. Naming the adapter after its library keeps two engines side by side unambiguous, e.g. when running the compatibility suite against both during a migration. The spike showed `ArrayBuffer` crosses as bytes cheaply in jsf, and that typed arrays should be avoided.

### 2. JS side

- **Libs bundle:** the real cheerio 1.0.0-rc.12, htmlparser2 12, dayjs, protobufjs 8 and @noble/ciphers, bundled with esbuild into one minified file (~1 MB, ~150 ms to evaluate per runtime), together with the host prelude. **The built bundle is committed** (user, Nov 9 2026) as a Dart string constant (`lib/src/runtime/runtime_bundle.g.dart`). That way it loads in any isolate and in tests without Flutter asset plumbing, and builds never need Node. It rarely changes: edit `js/` and run `tool/build_js.sh`. The output records a hash of its sources, and a plain Dart unit test fails if `js/` changed without a rebuild.
- **`urlencode`:** the real package, for exact LNReader parity, including legacy-charset URL encoding such as GBK search terms. An earlier stand-in saved ~500 KB, but measured start-up only improved ~16 ms per runtime (137 vs 153 ms), not worth a behavioural difference. `Buffer` is bundled for it but not exposed to plugins.
- **Storage is synchronous in LNReader** (`storage.get` returns a value). Each runtime therefore holds its plugin's storage in memory, loaded from the host at start-up, and persists writes write-behind through the host. The runtime is the only writer for its plugin's keys. Host-initiated changes, such as the plugin settings screen, are pushed in with `PluginRuntime.updateStorage`. Captured `localStorage`/`sessionStorage` works the same way (`setWebStorage`).
- **Host prelude:** JS implementations of `@libs/*` and the browser globals plugins assume (`fetch`, `Headers`, `Response`, `FormData`, `URL`, `TextDecoder`, `atob`, `setTimeout` and so on). Each I/O call goes through `__host(op, …)`. It mirrors LNReader's behaviour, including default headers, `fetchText` returning `''` on error, and gRPC-web framing in `fetchProto`.
- **Plugin loading:** the same `Function('require','module', …)` wrapper LNReader uses, so plugin code runs exactly as it does there.

### 3. Plugin worker (plugin isolate)

- After an out-of-memory or interrupt error, the worker disposes that plugin's runtime and starts a fresh one for the next call: leaked global state could otherwise keep it unusable.
- Owns one JS runtime per loaded plugin, created on first use and kept warm (start-up is about 150 ms). Idle runtimes are evicted after a few minutes or under memory pressure.
- Plugin calls are async, so many calls interleave in one isolate while they await HTTP. If parsing becomes a bottleneck, add a small pool of worker isolates, with each plugin pinned to one. That needs no interface change.
- Each runtime talks to the app through a `PluginBridge` (fetch, text decoding, storage writes). The worker implements it by forwarding host ops to the main isolate as messages. Network and storage state then has a single owner, shared with the WebView and the rest of the app.

### 4. `HostServices` (main isolate)

One interface the app implements; tests use fakes:

```dart
abstract interface class HostServices {
  Future<BridgeResponse> fetch(String pluginId, BridgeRequest request);
  Future<String> decodeText(Uint8List bytes, String encoding);   // non-UTF-8, e.g. gbk
  Future<Map<String, String>> readStorage(String pluginId);      // @libs/storage snapshot
  void writeStorage(String pluginId, String key, String? itemJson);
  Future<WebStorageSnapshot> readWebStorage(String pluginId);    // captured by the WebView
}
```

**Implemented in `packages/plugin_services`** (`AppHostServices`). The production implementation of `fetch` applies the user agent and default headers, the shared cookie jar, session mirroring (credentials scoped to the plugin's site domain), per-site concurrency and rate limits, and Cloudflare detection, which tells the UI to open the WebView. It also owns `Accept-Encoding` and decompression, since plugins send headers like `Accept-Encoding: gzip, deflate` that the client must not pass through blindly.

### 5. `PluginHost`: the app-facing API

```dart
abstract interface class PluginHost {
  Future<LoadedPlugin> load(PluginSource source);   // code + repo metadata
  Future<void> unload(String pluginId);

  Future<List<NovelItem>> popularNovels(String pluginId, int page,
      {bool showLatest = false, FilterValues? filters});
  Future<List<NovelItem>> searchNovels(String pluginId, String term, int page);
  Future<SourceNovel> parseNovel(String pluginId, String novelPath);
  Future<SourcePage> parsePage(String pluginId, String novelPath, String page);
  Future<String> parseChapter(String pluginId, String chapterPath);
  Future<String> resolveUrl(String pluginId, String path, {required bool isNovel});
}
```

- `LoadedPlugin` exposes metadata, filters and settings definitions, `imageRequestInit` and `webStorageUtilized` as Dart types.
- **Output validation:** plugin results are parsed into immutable Dart models. Missing or wrong fields are normalised where LNReader tolerates them (e.g. a missing cover becomes the default cover) and rejected otherwise. A broken plugin then can't corrupt the database.
- **Errors:** one sealed `PluginException` hierarchy, each carrying `pluginId` and the method name:
  - `PluginNotLoaded`, `PluginLoadError`.
  - `PluginScriptError`, with the JS error name and stack.
  - `PluginNetworkError`: the prelude's `fetch` rejects with a browser-style `TypeError('Failed to fetch …')`, which is how it's told apart from plugin bugs.
  - `PluginTimeout`: the call limit, or JS interrupted for running too long.
  - `PluginCrashed`: out of memory or the worker died. The runtime is recycled and a retry can succeed.
  - `PluginOutputError`.
- **Filters:** like LNReader, `popularNovels` receives the plugin's own filter definitions, with the user's selected values merged into `value`.
- **`resolveUrl`:** LNReader's rules. Absolute paths pass through; otherwise the plugin's `resolveUrl` is used (falling back to the path if it throws), else `site + path`.
- **Settings:** `setSetting` writes LNReader's storage item format through `HostServices` and pushes it into the running plugin.
- **Timeouts:** the engine interrupts synchronous runaways, and `PluginHost` adds a wall-clock limit per call (default 60 s), so hung requests can't stall a caller forever.
- **Cancellation:** callers can abandon a call; the result is discarded. Network-level cancellation can come later.
- **Worker crashes:** if the worker isolate dies, pending calls fail with `PluginCrashed`. The next call respawns it and reloads the plugin from persisted state.

## Trust model

Plugins are code from the repositories the user adds, run in the QuickJS sandbox (no files, database or other plugins) with only the app's HTTP bridge. The bridge doesn't restrict hosts, and requests carry the cookies stored for the requested URL, including logins made in the in-app web view. So a malicious plugin could read a logged-in page of another site. This is a known limitation, accepted for now (user, Nov 10 2026: the sites involved hold little of value, and the user picks the repositories). The fix, if it's ever needed: attach cookies only to the plugin's declared site and its subdomains (ignoring `www.`), logging requests sent without them. Searching sources that aren't installed (see the [roadmap](../roadmap.md)) loads plugins from every added repository, which widens exposure a little but not beyond what installing them would.

## Package layout

A pub workspace (one repo, several packages):

```
packages/
  plugin_host/         this design (Flutter package: jsf needs Flutter)
    lib/src/engine/    JsEngine + JsfEngine (only place importing jsf)
    lib/src/runtime/   PluginRuntime, PluginBridge (host op protocol),
                       runtime_bundle.g.dart (built bundle, committed)
    lib/src/worker/    plugin isolate, runtime cache            (next)
    lib/src/host/      PluginHost, host services, models, errors (next)
    js/                bundle sources, package.json, lockfile, build.mjs
    tool/build_js.sh   rebuilds the bundle (needs Node; run rarely)
    tool/test.sh       runs tests (builds jsf's native lib for flutter test)
    test/              unit tests (fake bridge), compat suite
app/                   the Flutter app, later
```

## Testing

- **Unit tests** with a fake `PluginBridge` and small hand-written HTML fixtures, committed. These cover the prelude (`fetchText` error handling, `fetchProto` framing, storage expiry, `require` surface), output validation, timeouts and error mapping.
- **Compatibility suite:** real published plugin builds, starting with AllNovelFull and Wuxia World, with HTTP recorded once and replayed. **Recordings are redacted at record time and committed** (user, Nov 9 2026), so the suite runs anywhere, including CI, and the repo can go public later without holding site content or secrets.
  - **What redaction keeps:** everything plugins parse with. That means HTML structure, tag names, attributes (`class`, `id`, `href`, `src`, `data-*`), URLs, JSON keys, numbers, dates, status codes and the response headers plugins read.
  - **What it replaces:**
    - **Prose** has every letter replaced by `x`/`X`, keeping digits, punctuation and whitespace, so length- and number-sensitive parsing still behaves. Prose means HTML text, prose attributes (`content`, `title`, `alt`…), string literals in inline scripts and JSON string values that have at least 5 words, at least 30 letters across several words, or at least 15 CJK characters. Text without spaces (URLs, slugs, ids) is never prose. Short metadata such as novel names and labels is kept.
    - **Protobuf bodies** (Wuxia World's gRPC-web) are walked without a schema. Printable UTF-8 prose fields are scrambled in place, keeping their byte length so every length prefix stays valid, and other fields are tried as nested messages. No per-plugin hook is needed.
    - **Non-UTF-8 pages** aren't supported yet: recording refuses them rather than saving unredacted content. That gets added when a non-UTF-8 plugin joins the suite.
  - **What it drops entirely:** `Cookie`, `Set-Cookie`, `Authorization` and any captured token headers. Images and other binary assets aren't recorded.
  - **Safety check:** redaction is idempotent, so a test re-redacts every committed recording and fails if anything would still change, or if credential headers are present.
  - **Record mode feeds the plugin the redacted responses**, so a recording is only saved if the plugin works on exactly what gets committed. This caught a redaction rule that scrambled chapter URLs.
  - **Assertions** check structure and counts (novels found, chapter list length, non-empty chapter HTML, titles), not prose.
  - **Modes:**
    - `replay` (default): never touches the network. A missing recording **skips** the test with the command to record it.
    - `record` (opt-in flag): fetches live, slowly and politely, redacts, and saves only complete successful responses. Connection failures, timeouts, Cloudflare challenges and 5xx responses fail the run and save nothing.
    - `live` (later, scheduled): runs against the real sites to catch site changes, reported separately from code failures.
- **Platforms:** CI runs on GitHub Actions Linux runners. The user tests Android, Windows and macOS on their own machines. On a private repo the GitHub Free plan includes $12/month of runner time (about 2,000 Linux minutes, 1,200 Windows or 190 macOS); public repos and self-hosted runners are free. That's enough for Linux tests on every push and occasional Windows or Android build jobs. macOS CI is best kept manual, or deferred until the repo is public.

## Plugin contract

This part is not a choice: it's what existing plugins expect. From `src/plugins/types` in the [reference source](../overview.md#reference-source):

- Required: `id, name, site, version, icon/iconUrl, popularNovels(page, {showLatestNovels, filters}), parseNovel(path), parseChapter(path), searchNovels(term, page)`.
- Optional: `parsePage(path, page)`, `resolveUrl(path, isNovel)`, `filters`, `pluginSettings`, `imageRequestInit` (headers for cover images), `webStorageUtilized`, repo-provided `customJS`/`customCSS` (injected into the reader).
- Filter types: `Text`, `Picker`, `Checkbox`, `Switch`, `XCheckbox` (include/exclude).
- Setting types: `Text`, `Switch`, `Select`, `CheckboxGroup`.
- Modules available to `require`: `cheerio`, `htmlparser2`, `dayjs`, `urlencode`, `@libs/fetch` (`fetchApi`, `fetchText`, `fetchProto`), `@libs/storage` (`storage`, `localStorage`, `sessionStorage`), `@libs/novelStatus`, `@libs/filterInputs`, `@libs/defaultCover`, `@libs/isAbsoluteUrl`, `@libs/aes` (`gcm`), `@libs/utils` (`utf8ToBytes`, `bytesToUtf8`), and `@/types/constants` (`NovelStatus`, `defaultCover`; the plugins repository's own TS path alias, which only novelfire and novelphoenix `require`; not in LNReader's list, where they'd get `undefined`). A scan of all 327 plugins in the v3.0.0 index (Nov 10 2026) found no other module outside this list.

## Compatibility test suite

Start with the [priority plugins](../priority-plugins.md). Grow to ~20 diverse real plugins, including ones using `fetchProto`, AES, plugin settings, `parsePage`, Cloudflare-protected sites and non-UTF-8 encodings.
