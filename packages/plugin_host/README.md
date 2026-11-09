# plugin_host

Runs LNReader-compatible JavaScript plugins and exposes them to the app as a Dart API. Design: [docs/architecture/plugin-host.md](../../docs/architecture/plugin-host.md).

## Status

| Layer | State |
|---|---|
| `JsEngine` interface + `JsfEngine` adapter | done |
| JS runtime bundle (cheerio, htmlparser2, dayjs, protobufjs, AES, `@libs/*`, browser globals) | done |
| `PluginRuntime` (one plugin in one engine) + `PluginBridge` host protocol | done |
| Plugin worker isolate, production host services, `PluginHost` typed API | next |
| Compatibility suite with redacted recordings | next |

## Layout

```
lib/src/engine/     JsEngine (interface), JsfEngine (only file importing jsf), default_engine.dart
lib/src/runtime/    PluginRuntime, PluginBridge + host op protocol, runtime_bundle.g.dart (generated)
js/src/             JS sources of the runtime bundle
js/build.mjs        bundles js/src with esbuild into runtime_bundle.g.dart
tool/build_js.sh    rebuilds the bundle (needs Node; run only after changing js/)
tool/test.sh        runs the tests (builds jsf's native library once)
```

## Tests

```sh
tool/test.sh                 # Linux/macOS: needs Flutter, CMake and a C compiler
```

`flutter test` alone doesn't build FFI plugins, so `tool/test.sh` compiles jsf's native library into `.dart_tool/` once and points jsf at it.

## Changing the JS bundle

Edit `js/src`, then run `tool/build_js.sh` and commit the regenerated `lib/src/runtime/runtime_bundle.g.dart`. A unit test fails if `js/` changes without a rebuild.
