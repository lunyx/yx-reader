# AGENTS.md

Guidance for AI coding agents working on this repository. This file is an index; the documentation lives in [`docs/`](docs/). Read the pages relevant to your task before starting.

Act as the lead engineer: follow sound architecture and best practices, and consult the user when unsure. See [working conventions](docs/conventions.md#role-and-decision-making).

A ground-up Flutter rewrite of LNReader that stays compatible with existing LNReader plugins.

## Contents

- [Project overview](docs/overview.md): goals, motivation, target platforms, LNReader reference source
- Architecture (mostly proposals; decisions are listed in [open decisions](docs/open-decisions.md#decided))
  - [Plugin host](docs/architecture/plugin-host.md): layers, `JsEngine`/`PluginHost` interfaces, isolates, package layout, testing, plugin contract
  - [Local data](docs/architecture/local-data.md): database choice, write batching, concurrency, data model
  - [Database schema](docs/architecture/schema.md): v1 tables (implemented in `packages/storage`)
  - [Sync](docs/architecture/sync.md): through the user's own storage (SMB, cloud drives, folders), not a server; sync scope, file layout, conflict rules
  - [Reader](docs/architecture/reader.md): native rendering of cleaned content, continuous cross-chapter scrolling, tap paging, read rule
  - [In-app WebView](docs/architecture/webview.md): Cloudflare, cookies, web storage capture
  - [Text to speech (TTS)](docs/architecture/tts.md): Edge online voices with system fallback, highlighting and following, navigation, settings, pronunciations; voices tried
  - [Book folders](docs/architecture/book-folders.md): novels from folders of EPUBs on the device or a WebDAV server (one subfolder per novel, one EPUB per volume), read in place, sections; quiet when a server is unreachable
- [Priority plugins](docs/priority-plugins.md): AllNovelFull and Wuxia World must work; the Wuxia World login problem and session mirroring
- Evaluations
  - [JS engine](docs/evaluations/js-engine.md): candidates, hands-on results; decided: `jsf` behind our own adapter
  - [WebView](docs/evaluations/webview.md): decided: `webview_all` (all checks passed on Android)
  - [Database](docs/evaluations/database.md): decided: drift
- Guides
  - [Writing a plugin](docs/guides/writing-a-plugin.md): how plugins work, a single-novel skeleton, distributing your own
  - [Hosting book folders](docs/guides/hosting-book-folders.md): serving EPUBs over WebDAV with nginx or Synology, reading away from home
  - [Releasing](docs/guides/releasing.md): `/release` (version bump and release notes for review; merging the bump to `main` releases), the release workflow, Obtainium
  - [Testing on a phone](docs/guides/phone-testing.md): pairing over Wi-Fi, `tool/phone.dart` to connect, install and read the log, why installs can be refused (signing)
- Ideas
  - [Reading companion](docs/ideas/reading-companion.md): remembering characters across thousands of chapters (not planned)
  - [Web recipes and translation](docs/ideas/web-recipes-and-translation.md): read arbitrary sites via browser automation, translate with a glossary (not planned)
- [Roadmap](docs/roadmap.md): feature inventory by phase (MVP, phase 2, phase 3, deferred)
- [Open decisions](docs/open-decisions.md): what's decided and what's still open
- [Working conventions](docs/conventions.md): role, decision-making, development and testing rules
  - **Run tests with the package's `tool/test.sh`** (e.g. `app/tool/test.sh`), never plain `flutter test`: it can't load the JS engine, so plugin tests fail. See [running tests](docs/conventions.md#running-tests).
