# Project overview

A ground-up rewrite of [LNReader](https://github.com/LNReader/lnreader) (a Tachiyomi-style light novel reader) in **Flutter**. No LNReader app code is reused. The one hard requirement is **compatibility with existing LNReader plugins** (the JS extensions published via `plugins.min.json` repositories, e.g. `https://github.com/LNReader/lnreader-plugins`), so users can add the same repository URLs and install the same plugins unchanged.

Motivation: the current React Native app has UI glitches and database problems (slow, effectively single-threaded updates). We also want desktop support and account-based sync across devices.

## Target platforms

- **Android** (primary) and **desktop** (Windows, macOS, Linux).
- iOS: nice to have, not a priority.
- Web: **out of scope** (CORS makes scraping impossible without a proxy).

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
