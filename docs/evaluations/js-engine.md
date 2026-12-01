# JS engine evaluation

> **Status: decided.** The user approved `jsf` with our own adapter on Nov 9 2026. Recorded in [open decisions](../open-decisions.md#decided).

**Choice: [`jsf`](https://pub.dev/packages/jsf) 1.2.1**, wrapped behind our own narrow `JsEngine` interface (see [plugin host](../architecture/plugin-host.md)) so it can be replaced.

## What the engine has to do

From the [plugin host](../architecture/plugin-host.md) design and the [priority plugins](../priority-plugins.md):

1. The same engine on Android, Windows, macOS and Linux (and ideally iOS), so plugins behave the same everywhere.
2. Modern JS (ES2020+) and BigInt. The cheerio/protobufjs bundle needs both.
3. Dart functions callable from JS that return a `Future`, which JS sees as a Promise. All I/O (`fetch`, storage) lives in Dart.
4. Binary data both ways without base64 round trips (`fetchProto` bodies).
5. Runs off the UI isolate.
6. Interrupting runaway scripts and capping memory. Plugins are third-party code.
7. No ambient capabilities. The engine should not give plugins file, network or process access; the host decides what they get.
8. Maintained, permissive licence, simple native build.

## Candidates

Found on pub.dev, Nov 2026.

| Package | Engine | Platforms | Last release | Notes |
|---|---|---|---|---|
| **jsf** | QuickJS (Bellard, 2026-06-04), C via FFI | Android, iOS, macOS, Linux, Windows (+ web, OpenHarmony) | 1.2.1, Oct 2026 | Async Dart callbacks become Promises, binary conversion, timeout, memory limit, `JsWorker`. Builds from C with CMake. 22 GitHub stars, one main maintainer. MIT. |
| **fjs** | QuickJS via rquickjs (Rust) + AWS LLRT modules | Android, iOS, macOS, Linux, Windows | 3.3.2, Sep 2026 | Well maintained (fluttercandies org, 114 stars). Needs a Rust toolchain or downloads prebuilt binaries at build time. Compiles in LLRT's fs, net, child_process, dns and http modules. One multiplexed "bridge" callback. Pins `flutter_rust_bridge` to an exact version. MIT. |
| flutter_js | QuickJS on Android/Windows/Linux, **JavaScriptCore on iOS/macOS** | all | 0.8.7, Jan 2026 | Most popular, but runs a different engine on Apple platforms, 80 open issues, slow releases. |
| **quickjs_engine** | QuickJS-NG 0.14 | all | 0.1.7, Nov 2026 | flutter_js-compatible fork, very new, part of an SVG project. Tested hands-on; see below. |
| flutter_qjs / flutter_qjs_next | QuickJS | all | 2022 / Sep 2026 | Original abandoned; `_next` fork has 2 stars. |
| quickjs_runtime, qjs, quickjs | QuickJS | all | 2024–2026 | Small, young, or synchronous-only host callbacks. |
| Own FFI binding (ffigen + quickjs-ng) | QuickJS-NG | all | n/a | Full control, but we'd build and maintain what jsf already does (Promise bridge, job loop, conversions, timeouts). Kept as the fallback if jsf goes stale. |

## Hands-on test (Linux)

The spike (`spikes/js-engine`, removed from the repository on Nov 17 2026; the last commit that has it is `ee897d0`) runs the **real published plugin builds** of AllNovelFull 2.3.5 and Wuxia World 0.5.1 against the real cheerio 1.0.0-rc.12, htmlparser2 12, dayjs, protobufjs 8 and @noble/ciphers bundle (524 KB minified), using LNReader's `Function('require','module',…)` loading. HTTP is recorded once from the live sites (8 requests in total) and replayed afterwards.

jsf results (all passed):

| Check | Result |
|---|---|
| AllNovelFull: popularNovels → parseNovel → parseChapter | 20 novels; novel with 2,166 chapters (AJAX chapter list); chapter text OK |
| Wuxia World: JSON popular list; `fetchProto` gRPC-web for novel, chapter list and chapter | 50 novels; 357 chapters; chapter text OK. BigInt and binary request/response bodies work |
| Same runs inside a background isolate (`Isolate.run`) | Works, including async Dart callbacks |
| Runaway `for(;;){}` with a 300 ms limit | Interrupted after ~308 ms, runtime still usable |
| 32 MB memory limit | Enforced, runtime still usable |

Timings with replayed HTTP, debug Dart VM, release QuickJS, cloud container (indicative only):

| Step | AllNovelFull | Wuxia World |
|---|---|---|
| Evaluate the libs bundle in a fresh runtime | 120–200 ms | 120–170 ms |
| Load plugin | < 30 ms | < 5 ms |
| popularNovels | 160–230 ms | 90–110 ms |
| parseNovel | 450–600 ms (2,166 chapters) | 100–120 ms |
| parseChapter | 80–140 ms | 20–40 ms |

The ~150 ms bundle start-up means runtimes should be created once and reused (or kept in a small pool), not created per call. Precompiling the bundle to QuickJS bytecode is a possible later optimisation.

Things learned that the host design needs:
- Pass binary data to Dart as `ArrayBuffer`. jsf converts typed arrays to a boxed `JsTypedArray` (slow), but `ArrayBuffer` becomes a `Uint8List` directly.
- The runtime must be created and used in one isolate, so the host owns a dedicated plugin isolate (or a pool) and does its HTTP there or via messages to the network layer.
- jsf's own `JsWorker` can't take Dart callbacks, so we use plain `Isolate`s rather than `JsWorker`.
- jsf's built-in fetch stays disabled; ours goes through the shared cookie jar and [session mirroring](../priority-plugins.md#proposal-session-mirroring).

## Hands-on comparison: quickjs_engine

Same test, same plugins, same recorded HTTP, using its low-level `QuickJsRuntime2` API (the higher-level flutter_js API passes everything as JSON strings).

| Check | Result |
|---|---|
| AllNovelFull and Wuxia World end to end, incl. protobuf and binary bodies | **Pass**, after adding polyfills ourselves for `URL`, `URLSearchParams` (core-js) and `TextEncoder`/`TextDecoder` (Dart host functions). Without `URL`, AllNovelFull fails. |
| Background isolate | Pass |
| 32 MB memory limit | Pass, runtime still usable |
| Runaway `for(;;){}` with a 300 ms limit | **Fail: hangs forever.** The Dart API accepts a `timeout`, but the native `jsNewRuntime` takes no timeout argument and installs no interrupt handler, so the value is silently dropped. A runaway plugin would freeze its isolate permanently. |

Timings (replayed HTTP, same container): popularNovels 150–170 ms / 10–60 ms, parseNovel 320–390 ms / 120 ms, parseChapter 55–75 ms / 40 ms (AllNovelFull / Wuxia World). Roughly 20–30% faster than jsf on AllNovelFull; the same order of magnitude, and well below network time.

Other differences found while porting:
- **Promises aren't driven automatically.** The event-loop dispatch is commented out, so the host has to pump pending jobs itself (the spike polls every 1 ms).
- **No `URL`, `TextEncoder`/`TextDecoder` or timers** built in. We'd ship and maintain polyfills.
- **Manual reference management** (`JSRef.dupRecursive` / `free`) for values crossing into Dart, inherited from flutter_qjs. Easy to leak.
- Imports Flutter's `MethodChannel` at library level (flutter_js heritage), though the QuickJS path doesn't use it.
- QuickJS-NG is the more actively developed QuickJS fork, which is a plus.

Verdict: it runs the plugins and is a bit faster. But it has a broken safety feature we'd have to fix in a fork, missing web APIs we'd have to polyfill, and a lower-level, leak-prone API. jsf remains the recommendation. quickjs_engine is the best fallback if jsf stalls, together with fixing its interrupt handler, which is a small C change.

## What similar open-source Flutter apps use

Checked Nov 9 2026 from each project's `pubspec.yaml` (stars rounded):

| App | Stars | Runs JS extensions with |
|---|---|---|
| Venera (comic reader, archived Apr 2026) | 11.4k | `flutter_qjs`, own git fork |
| PicaComic (archived) | 8.7k | `flutter_qjs`, own git fork |
| Miru (anime/manga) | 5.8k | `flutter_js` from pub |
| Mangayomi (manga/anime, Tachiyomi-style) | 4.4k | `flutter_qjs`, own git fork (plus a Rust library) |
| Mikan Flutter | 1.4k | `fjs` |
| Dartotsu | 0.6k | `flutter_qjs`, own git fork (via its extension bridge) |

Takeaways:
- There is no well-maintained, widely shared package. The most common pattern is to **fork ekibun's `flutter_qjs` and maintain it in-house** (163 stars, one maintainer). Its pub release is from 2022, but its GitHub repo has an unreleased 0.4.0 (pushed Oct 2026) with QuickJS-NG, automatic event loop and interrupt timeouts.
- Every option is effectively maintained by one person or a small team: jsf (22 stars), flutter_qjs (163), flutter_js (542, slow), fjs (114, org-owned).
- So the deciding factor is less "which package is popular" and more "which one we'd be comfortable owning". Keep the engine behind our `JsEngine` interface and plan to fork or vendor whichever we pick.

**fjs was not run.** Building it compiles Rust git dependencies, and this session's permission policy blocked that. The comparison above is from its source, docs and dependency list.

## Why jsf

- Meets every requirement above, shown with the two plugins that matter.
- The same upstream QuickJS on every platform (unlike flutter_js).
- Small and plain: C plus Dart FFI, no Rust toolchain, no prebuilt binary downloads, no file/network/process built-ins compiled in (unlike fjs). Less to trust for running third-party code.
- Async callbacks, binary conversion, interrupts and memory limits come built in, so we don't have to write and maintain them.

## Risks and mitigations

- **Bus factor:** one main maintainer, small community. Mitigation: only the `JsfEngine` adapter touches jsf. The package is MIT, about 13k lines of Dart plus upstream QuickJS, so it's forkable. Fallbacks are fjs or our own quickjs-ng binding, behind the same interface.
- **Only tested on Linux so far.** The user tests Android, Windows and macOS on their own machines once there's a runnable app build. iOS and macOS use Swift Package Manager; jsf 1.2.1 fixed an archive issue there, so check it early.
- **QuickJS is not a security sandbox against hostile code.** True of every candidate. The host limits what plugins can reach (no file system, network only through our fetch, credentials scoped per domain), and runs them with time and memory limits.

## iOS App Store and the engine choice

Checked Nov 9 2026 against the [App Store Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) (last updated Oct 16 2026) and the Apple Developer Program License Agreement.

- **The engine doesn't matter to Apple.** License Agreement 3.3.1(B) allows downloaded *interpreted* code on any engine, as long as it doesn't change the app's advertised purpose, doesn't bypass OS security, and doesn't create an app store. Older wording that singled out WebKit/JavaScriptCore is gone. Guideline 2.5.6 requires WebKit only for apps that browse the web, which applies to our in-app WebView, not plugin execution.
- **Guideline 4.7** explicitly allows "JavaScript … plug-ins" not embedded in the binary, with conditions: filter and report objectionable content (4.7.1), expose no native APIs to plugins without Apple's permission (4.7.2), share no data or permissions with a plugin without consent each time (4.7.3), publish an index of offered plugins with universal links (4.7.4), and age-restrict plugins above the app's rating (4.7.5). Users adding arbitrary third-party repositories fits poorly with 4.7.4 and 4.7.5.
- **The real obstacle is content, not code.** Guideline 5.2.2 requires permission under each site's terms to display its content, and 5.2.1 bars copyrighted works used without permission. Scraper plugins for unlicensed aggregator sites (e.g. AllNovelFull's site) would very likely be rejected under this. Similar reader apps are generally distributed outside the App Store for this reason.

Conclusion: JavaScriptCore on iOS would not help with App Store approval. jsf everywhere stays the recommendation. iOS distribution (sideloading, TestFlight, EU alternative marketplaces) is a separate [open decision](../open-decisions.md).

## If approved

Build the plugin host package on jsf (see [plugin host](../architecture/plugin-host.md)): `JsEngine` adapter, a plugin isolate with a runtime per installed plugin (or a pool), the full `@libs/*` surface in Dart, and a fixture-based compatibility suite, starting with the spike's two plugins.
