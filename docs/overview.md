# Project overview

A ground-up rewrite of [LNReader](https://github.com/LNReader/lnreader) (a Tachiyomi-style light novel reader) in **Flutter**. No LNReader app code is reused. The one hard requirement is **compatibility with existing LNReader plugins** (the JS extensions published via `plugins.min.json` repositories, e.g. `https://github.com/LNReader/lnreader-plugins`), so users can add the same repository URLs and install the same plugins unchanged.

Motivation: the current React Native app has UI glitches and database problems (slow, effectively single-threaded updates). We also want desktop support and account-based sync across devices.

## Target platforms

One Flutter codebase and one UI for every platform. No separate phone and desktop apps.

- **Android, Windows, macOS, Linux.** iOS is nice to have. Web is **out of scope** (CORS makes scraping impossible without a proxy).
- **Adapt to the window, not the platform.** Layout follows the available size (breakpoints such as phone, tablet, wide) and reflows immediately when it changes: window resize, rotation, foldables, split screen. A phone-sized desktop window gets the phone layout; a tablet gets the wide one.
- **Support every input everywhere.** Touch, mouse and keyboard (hover, right-click/long-press menus, keyboard shortcuts, scroll wheel), whichever device is in use.
- **Where the platform list still matters:**
  - Every package with native code (JS engine binding, WebView, database, background work, TTS) must support all target platforms. Check this when choosing one; WebView and background scheduling are the likely gaps.
  - A few features only exist on some platforms (volume-button paging, Material You colors, Android background scheduling). Put these behind small platform checks, not separate screens.
  - **Back** (user, Nov 10 2026): every screen goes through the router, so Back always returns to the previous screen. Back at the top of another tab goes to Library. Back from Library sends the app to the background on Android (as Android 12+ does for launcher apps) instead of finishing it, so the session, including the debug log, survives.
  - **Notification taps** open with a fresh Library → screen back stack.
  - Test on each platform.

## Languages

Chinese (and other CJK) sources are likely, especially with [web recipes and translation](ideas/web-recipes-and-translation.md). Keep these working:

- **Encodings:** non-UTF-8 pages (GBK/GB2312/GB18030, Big5, Shift-JIS, EUC-JP, EUC-KR) are decoded on the Dart side (`plugin_services` `decodeText`, tested against bytes from the standards). `urlencode` is the real package, so legacy-charset search URLs work. The compatibility-test redactor still refuses non-UTF-8 recordings and needs charset support when the first such plugin joins.
- **Text handling:** text anchors and redaction already treat CJK runs (no spaces) as prose. Flutter handles CJK line breaking.
- **Fonts:** reader fonts need a CJK fallback; bundled Latin fonts fall back to system CJK fonts.
- **Name detection** in the [reading companion](ideas/reading-companion.md) relies on capitalization, which Chinese doesn't have. For CJK, use the translation glossary, word segmentation or AI extraction instead.

## Reference source

LNReader master at commit `dc394e8` (Oct 24 2026, after the v2.1.4 release tag `a0c20e2`) is the behavioral reference. Clone it next to this repo for lookup when needed:

```
git clone --depth 1 https://github.com/LNReader/lnreader.git ../lnreader-ref
```

Key reference paths:
- `src/plugins/pluginManager.ts`: plugin loading, `require` shim, install/update
- `src/plugins/types/index.ts`, `src/plugins/types/filterTypes.ts`: plugin contract
- `src/plugins/helpers/fetch.ts`, `src/plugins/helpers/storage.ts`: host APIs
- `src/database/schema/*.ts`: data model
- `src/hooks/persisted/useSettings.ts`: every user setting and its default
- `assets/reader/js/*`: the reader's WebView JS (~2,400 lines)
- `src/services/*`: downloads, updates, backup, EPUB, trackers, migration, background tasks

Match LNReader's behavior where it's sensible. Don't copy its bugs.
