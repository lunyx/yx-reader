# JS engine spike

Throwaway test harness behind [the JS engine evaluation](../../docs/evaluations/js-engine.md). It runs real LNReader plugin builds (AllNovelFull, Wuxia World) on [`jsf`](https://pub.dev/packages/jsf) and [`quickjs_engine`](https://pub.dev/packages/quickjs_engine) with a minimal host shim (`prelude.js`). Not production code; the real plugin host will be a proper package.

## Run (Linux)

```sh
./fetch_fixtures.sh              # plugin builds + JS libs bundle
flutter pub get
# Build jsf's native library (Flutter does this for apps, but not for `flutter test`):
cmake -S ~/.pub-cache/hosted/pub.dev/jsf-1.2.1/src -B /tmp/jsf-build -G Ninja -DCMAKE_BUILD_TYPE=Release
ninja -C /tmp/jsf-build
JSF_LIBRARY_PATH=/tmp/jsf-build/libjsf.so flutter test test/jsf_test.dart

# quickjs_engine comparison:
cmake -S ~/.pub-cache/hosted/pub.dev/quickjs_engine-0.1.7/native -B /tmp/qe-build -G Ninja -DCMAKE_BUILD_TYPE=Release
ninja -C /tmp/qe-build
LIBQUICKJSC_TEST_PATH=/tmp/qe-build/libquickjs_c_bridge_plugin.so flutter test test/qe_test.dart
```

`qe_test.dart`'s "interrupts runaway JS" test hangs: quickjs_engine ignores its timeout (see the evaluation). Skip it with `--plain-name`.

The first run records HTTP responses from the live sites into `fixtures/http/` (a few requests, spaced out). Later runs replay them. Fixtures are git-ignored because they contain site content.
