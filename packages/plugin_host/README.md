# plugin_host

Runs LNReader-compatible JavaScript plugins and exposes them to the app as a Dart API. Design: [docs/architecture/plugin-host.md](../../docs/architecture/plugin-host.md).

## Status

| Layer | State |
|---|---|
| `JsEngine` interface + `JsfEngine` adapter | done |
| JS runtime bundle (cheerio, htmlparser2, dayjs, protobufjs, AES, `@libs/*`, browser globals) | done |
| `PluginRuntime` (one plugin in one engine) + `PluginBridge` host protocol | done |
| Plugin worker isolate (runtime per plugin, recycling, idle eviction, respawn) | done |
| `PluginHost` typed API: models, validation, errors, timeouts, filters, settings | done |
| Production `HostServices` (HTTP, cookies, session mirroring, charset decoding, storage) | done, in `packages/plugin_services` |
| Compatibility suite: AllNovelFull 2.3.5, Wuxia World 0.5.1, redacted recordings | done |

## Usage

```dart
final host = await PluginHost.start(services: myHostServices);
await host.load(PluginSource(id: 'anf.net', code: pluginJs));
final novels = await host.popularNovels('anf.net', 1);
final novel = await host.parseNovel('anf.net', novels.first.path);
final html = await host.parseChapter('anf.net', novel.chapters.first.path);
```

Failures are `PluginException` subclasses: `PluginNotLoaded`, `PluginLoadError`, `PluginScriptError`, `PluginNetworkError`, `PluginTimeout`, `PluginCrashed`, `PluginOutputError`.

## Layout

```
lib/src/engine/     JsEngine (interface), JsfEngine (only file importing jsf), default_engine.dart
lib/src/runtime/    PluginRuntime, PluginBridge + host op protocol, runtime_bundle.g.dart (generated)
lib/src/worker/     worker isolate and its main-isolate handle (PluginWorker)
lib/src/host/       PluginHost, HostServices, models, plugin metadata, errors
js/src/             JS sources of the runtime bundle
js/build.mjs        bundles js/src with esbuild into runtime_bundle.g.dart
tool/build_js.sh    rebuilds the bundle (needs Node; run only after changing js/)
tool/test.sh        runs the tests (via the repo-root tool/flutter_test_with_jsf.sh)
```

## Tests

```sh
tool/test.sh                 # Linux/macOS: needs Flutter, CMake and a C compiler
```

`flutter test` alone doesn't build FFI plugins, so `tool/test.sh` compiles jsf's native library into `.dart_tool/` once and points jsf at it.

## Compatibility suite

`test/compat/` runs real published plugin builds (`plugins/`, MIT, from lnreader-plugins) against committed, redacted site recordings (`recordings/`). It runs offline as part of `tool/test.sh`.

```sh
dart run tool/fetch_compat_plugins.dart   # update plugin builds to the published versions
tool/record_compat.sh [plugin id]         # re-record from the live sites (polite, redacted)
```

To add a plugin, list it in `test/compat/plugins/plugins.json`, fetch, then record.

## Changing the JS bundle

Edit `js/src`, then run `tool/build_js.sh` and commit the regenerated `lib/src/runtime/runtime_bundle.g.dart`. A unit test fails if `js/` changes without a rebuild.
