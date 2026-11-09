# yx reader app

The Flutter app: Riverpod for state, go_router for navigation, adaptive layout (bottom bar when narrow, side rail when wide). Uses `packages/plugin_host`, `packages/plugin_services` and `packages/storage`.

| Area | Where |
|---|---|
| Startup and service wiring | `lib/core/services.dart` |
| Sources: repositories, install, browse/search | `lib/sources/` |
| Novel page and fetching | `lib/novel/` |
| Native reader (cleaned content, continuous cross-chapter scrolling, tap paging, read rule, text-anchor positions) | `lib/reader/` |
| In-app browser (Cloudflare, logins via session mirroring, web storage) | `lib/webview/` |
| Library, history, settings | `lib/library/`, `lib/history/`, `lib/settings/` |

```sh
flutter run                                   # on a connected device or desktop
flutter build apk --release --split-per-abi   # Android APKs
tool/test.sh                                  # tests (builds the JS engine's native lib for flutter test)
```

Status: first runnable build, Android first. The application ID is still a placeholder (`dev.yxreader.yx_reader`) until it's decided.
