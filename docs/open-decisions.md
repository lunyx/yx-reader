# Open decisions

Ask the user before committing to any open item, and record the outcome under **Decided** once settled.

## Decided

- **JS engine: [`jsf`](https://pub.dev/packages/jsf)**, used only through our own narrow `JsEngine` adapter so it can be replaced (user, Nov 9 2026). Reasoning: [JS engine evaluation](evaluations/js-engine.md). Fallbacks: a flutter_qjs fork or our own QuickJS-NG binding.
- **Built JS bundle is committed**; rebuilt with a script when `js/` changes (user, Nov 9 2026). See [plugin host](architecture/plugin-host.md#2-js-side).
- **Monorepo:** one repository as a pub workspace; `packages/plugin_host` first, `app/` later (user, Nov 9 2026).
- **Compatibility recordings are committed, redacted** (prose replaced with placeholders, credentials dropped) so CI can run them and the repo can go public later (user, Nov 9 2026). See [plugin host](architecture/plugin-host.md#testing).
- **Local database: drift on SQLite** (user, Nov 9 2026). See the [database evaluation](evaluations/database.md). Local tables are built sync-ready; the sync mechanism is decided in phase 2 ([sync](architecture/sync.md)).
- **WebView: webview_all**, behind our own interface (user, Nov 9 2026). On Android, cookie reading, session mirroring (Wuxia World), offscreen renewal and Cloudflare clearance reuse all passed. Desktop gets verified on first desktop run. See the [WebView evaluation](evaluations/webview.md).
- **App state and navigation: Riverpod and go_router** (user, Nov 9 2026).
- **Reader: one continuous vertically scrolling column across chapters**, with tap paging that's always on, a setting to disable swipe scrolling, the previous and next chapters preloaded, and a chapter marked read once the next chapter's text is visible (user, Nov 9 2026). See [reader](architecture/reader.md).
- **Reader renders natively in Flutter from cleaned content** (chapter HTML reduced to a block list; the user's typography and colors applied), not a WebView (user, Nov 9 2026). See [reader](architecture/reader.md#rendering-native-flutter-from-cleaned-content).
- **Background downloads on Android: our own foreground service** (`DownloadService.kt`, a method channel and a `BackgroundKeepAlive` interface), running whenever the download queue has work, rather than the `flutter_foreground_task` package (user, Nov 9 2026). See [sync: offline](architecture/sync.md#offline-for-long-periods).
- **No bundled plugin repository** (user, Nov 10 2026). The app ships no repository URL and adds none on first start. Users add the repositories they want (Browse > Repositories). Adding one checks that the address serves a plugin list, and the dialog notes that plugins run code from the repository. Existing installs keep what they have. This keeps the app itself free of any particular content source.
- **Logged-in sources: session mirroring** (user, Nov 18 2026), not per-plugin fixes. The in-app browser records the auth header a site's own code sends, and plugin requests to that site replay it. A login that has run out is renewed in a hidden browser as part of library updates. See [priority plugins](priority-plugins.md#proposal-session-mirroring).

- **Release signing key: the key the installed app already has** (user, Nov 22 2026). The first builds came from a cloud session and were signed with its generated debug key; that key (certificate SHA-256 `21:5C:1A:B8:…:A9:1A:F6:29`) is now the app's release key, so installs update in place and keep their data. It stays private, outside the repository, with a backup kept by the user; builds read it from `android/key.properties` or `YX_SIGNING_*` variables and fall back to the debug key without it. See [phone testing](guides/phone-testing.md#signing-why-an-install-can-be-refused). Moving to a key with a non-default password can be done later with Android's key rotation (needs this key), not an uninstall.
- **Releases start when a new version reaches `main`**, not when a tag is pushed (user, Dec 20 2026). The release workflow reads the version from `app/pubspec.yaml` and `app/lib/core/app_info.dart` (they must match), and when there is no tag `v<version>` yet it builds, creates the tag on that commit and publishes. A version bump can then go through a pull request, which a cloud session can open but can't follow with a tag push. Release notes are one file per release in a folder per major version, `release-notes/<major>/<version>.md`, rather than tag messages or a single `CHANGELOG.md`: no parsing, and no file that grows forever. See [releasing](guides/releasing.md).

- **TTS voice: Microsoft's online voices (Edge), through `flutter_edge_tts`** (user, Nov 22 2026), with the platform's own voice as the fallback and a "Use system voice only" setting. Chosen by ear after system voices, on-device models (Piper, Supertonic, Kitten, Pocket TTS, Kokoro) and Chatterbox on a GPU. It is unofficial (Microsoft offers it for Edge and can change or block it); the user accepted that risk. Azure Speech is the official way to the same voices if it breaks. See [text to speech](architecture/tts.md).

- **Book folders: EPUB folders on the device or a WebDAV server** (user, Nov 28 2026). "Local" becomes one kind of location of a *book folder*; any number can be added, each its own source under its own name. Servers are reached over WebDAV (what NAS boxes, Nextcloud, rclone and nginx serve), one address per folder (no away-from-home fallback), and an unreachable server is skipped quietly like an offline source. A password, when a server needs one, is kept in the platform's secure storage through `flutter_secure_storage` (user, Nov 28 2026), not the database. See [book folders](architecture/book-folders.md#book-folders-on-the-device-or-a-server).

- **Sync scope: sync is also the backup** (user, Nov 30 2026). Beyond the reading-state rows, the sync folder keeps what can't be fetched again once a source goes dark: book folder definitions and their parsed volumes, and the chapter lists, downloaded chapter content, covers and images of library novels. Since Dec 11 2026 the content kinds are each the user's choice (on by default), as the storage is theirs. That copy isn't tied to each device's downloads, and a device folder's downloaded novels are readable on other devices without the EPUB. Sync itself is still deferred. See [what syncs](architecture/sync.md#what-syncs).
- **Sync through the user's own storage, not a server** (user, Dec 11 2026): a sync folder on a NAS share (SMB), a cloud drive (Google Drive, OneDrive, Dropbox) or a local folder, instead of a Postgres backend (Supabase). No backend to host, no API, no accounts. Each device writes only its own change files, and content files are written once, so plain storage without locks is safe. WebDAV is an advanced option, not the first backend: it needs a server set up with admin access. See [how it works](architecture/sync.md#how-it-works).
- **Covers stored 600 px wide as JPEG** (user, Nov 30 2026), locally and for sync; the largest place a cover is shown needs at most about that. Encoded with `package:image` (not added yet). See [covers](architecture/sync.md#covers).

## Open

### Technology

- Plugin host design: interfaces, isolate model (see [plugin host](architecture/plugin-host.md)). Proposal awaiting review.
- Bundling cheerio/htmlparser2 into the JS runtime vs other HTML-parsing approaches.
- First sync storage backend: SMB plus local folders, or Google Drive (see [storage backends](architecture/sync.md#storage-backends)).
- Sync conflict rules (proposed: last write wins per row, `read` sticky). Chapter images: size cap, re-encoding ([open](architecture/sync.md#open-chapter-images)).
- HTTP client for plugin requests. **Recommendation:** Dart's own `HttpClient` behind our interface, since it passed the Cloudflare test on Android; switch per platform to native stacks (`cronet_http`, `cupertino_http`) only if a site rejects it. Nov 20 2026: AllNovelFull challenged it from a home address only because it claimed to be Chrome; an honest user agent passes, so a challenged request now retries with one ([webview](architecture/webview.md#cloudflare-solver-byparr)) rather than needing another client.
- Windows packaging: MSIX or a traditional installer. It decides how the app gets its ID and name in the Windows media overlay (see [TTS](architecture/tts.md)); until then the overlay shows "Unknown Application" (user, Nov 23 2026).

### Scope

- Feature phasing in the [roadmap](roadmap.md).
- Whether to import LNReader backups.
- iOS distribution channel, if iOS is pursued. The App Store is unlikely because of content rules (Guideline 5.2.2), not the JS engine; see the [JS engine evaluation](evaluations/js-engine.md#ios-app-store-and-the-engine-choice).
- **Source health detection** (user request, Nov 9 2026). Proposal, not decided:
  - *Passive, always on:* record the outcome of real plugin calls (browsing, library updates, downloads). Parse errors and empty results are told apart from network failures and Cloudflare checks. Repeated parse failures mark the source "possibly broken", with a badge on Sources and the novel screen.
  - *On startup, at most once a day:* re-read the repository indexes (one small request per repository) to flag plugin updates and plugins removed from the repository. A broken source with an update available suggests updating.
  - *Active check on demand* ("Check sources"): page 1 of popular novels for each installed source, reported as OK, broken or blocked. Not on every startup, since it hits every site and is slow; library updates already exercise the sources you use.
