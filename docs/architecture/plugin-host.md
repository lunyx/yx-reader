# Plugin host

> **Status: proposal.** Nothing on this page has been decided. Confirm with the user before building on it; see [open decisions](../open-decisions.md).

Highest risk; proposed to build first.

Plugins are JavaScript and must be executed; there is no way to be compatible without a JS engine.

- Candidate engine: **QuickJS** (e.g. `flutter_js` / `flutter_qjs`; evaluate which is better maintained and supports all targets). The JS engine is a sandbox for plugin code only; the rest of the app never touches JS.
- Proposed: **bundle the real `cheerio` + `htmlparser2`** (and `dayjs`, `urlencode`, `protobufjs`, AES-GCM) into a prebuilt JS bundle loaded into each runtime. Bridging cheerio to Dart's `html` package looks like a bad fit: per-call bridge crossings would be far too slow and the API surface too large to replicate faithfully.
- Proposed: implement I/O host APIs **in Dart** and expose them to JS:
  - `@libs/fetch`: `fetchApi(url, init)` returns a Response-like object; `fetchText(url, init, encoding?)` returns '' on error; `fetchProto(protoInit, url, init)` (gRPC-web framing, see reference). Apply LNReader's default headers and the user-configurable User-Agent. Share a cookie jar with the [in-app WebView](webview.md).
  - `@libs/storage`: `storage` (per-plugin key-value with optional expiry: `set/get(key, raw?)/delete/clearAll/getAllKeys`), plus read-only `localStorage.get()` / `sessionStorage.get()` holding values captured from the site via the WebView screen (used by plugins with `webStorageUtilized`).
  - Static modules: `@libs/novelStatus`, `@libs/filterInputs`, `@libs/defaultCover`, `@libs/isAbsoluteUrl`, `@libs/aes` (`gcm`), `@libs/utils` (`utf8ToBytes`, `bytesToUtf8`).
- Provide **browser globals** plugins assume: `fetch`, `Headers`, `Response`, `FormData`, `URL`, `URLSearchParams`, `FileReader`, `TextDecoder`/`TextEncoder`, `atob`/`btoa`, `setTimeout`, `console`.
- Plugin load mirrors LNReader: `Function('require','module', 'const exports = module.exports = {}; <code>; return exports.default')`.
- Logged-in sources: sessions can live in cookies, `localStorage`/`sessionStorage`, or bearer tokens (Wuxia World uses tokens in `localStorage`; see [priority plugins](../priority-plugins.md#wuxia-world-why-login-doesnt-work-in-lnreader)). Persist all of them per plugin.
- Concurrency: plugin work is mostly awaiting HTTP, so async within one runtime usually suffices. If parsing becomes a bottleneck, run a small pool of runtimes in separate isolates.
- Proposed: keep the host behind a Dart interface (`PluginRuntime`) so the engine can be swapped.

## Plugin contract

This part is not a choice: it's what existing plugins expect. From `src/plugins/types` in the [reference source](../overview.md#reference-source):

- Required: `id, name, site, version, icon/iconUrl, popularNovels(page, {showLatestNovels, filters}), parseNovel(path), parseChapter(path), searchNovels(term, page)`.
- Optional: `parsePage(path, page)`, `resolveUrl(path, isNovel)`, `filters`, `pluginSettings`, `imageRequestInit` (headers for cover images), `webStorageUtilized`, repo-provided `customJS`/`customCSS` (injected into the reader).
- Filter types: `Text`, `Picker`, `Checkbox`, `Switch`, `XCheckbox` (include/exclude).
- Setting types: `Text`, `Switch`, `Select`, `CheckboxGroup`.

## Compatibility test suite

Start with the [priority plugins](../priority-plugins.md). Maintain a list of ~20 diverse real plugins (including ones using `fetchProto`, AES, plugin settings, `parsePage`, Cloudflare-protected sites, non-UTF-8 encodings) and an integration test that runs each method against them.
