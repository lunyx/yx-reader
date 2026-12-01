# Accounts and sync

> **Status: deferred** (user, Nov 9 2026). Early versions are local-only; no server sync yet. The local data is built sync-ready, and the touchpoints below record where sync will plug in. The backend choice remains a proposal; see [open decisions](../open-decisions.md).

## Where sync will plug in (touchpoints)

Keep this list current as features are built:

| Area | What's already in place | What sync adds |
|---|---|---|
| Synced tables: `novel`, `chapter_state`, `novel_setting`, `category`, `novel_category`, `repository`, `installed_plugin` (minus `code`), `setting` (an allowlist of keys) | UUID or natural keys; every DAO write stamps `updated_at`; removals are tombstones (`deleted_at`) | **Push:** rows with `updated_at` after the last-pushed watermark. **Pull:** server rows changed after the last-pulled watermark. Both watermarks go in a small `sync_state` table. |
| Merge rules | `read` sticky, position last-write-wins (see [local data](local-data.md)) | Applied when pulled rows meet local rows |
| Tombstones | Kept forever for now; cleanup doesn't purge them | Purge once the server has confirmed them |
| Accounts | Single local database | One database file per signed-in account. On first sign-in, local data is merged into the account. Sign-out keeps or clears the file (user choice). |
| Plugins on a new device | `installed_plugin` keeps the list; code is device-local | After pulling the list, reinstall each plugin from its repository |
| Scope | Decided, see [what syncs](#what-syncs-user-nov-30-2026) | `book_folder` and `book_folder_volume` become synced tables (they need `updated_at`/`deleted_at`); chapter-list snapshots, chapter content and covers go to object storage |
| Settings | `setting` table | Allowlist of keys that sync (reader preferences yes; device-specific ones no) |

## What syncs (user, Nov 30 2026)

Sync is also the backup. The test: **after losing a device, or a source going dark, another device can still read what you had.** That puts more on the server than the reading-state rows: anything that can't be fetched again once a source is gone. Sizes from the user's phone (Nov 30 2026) for scale: downloaded and auto-saved chapters 13 MB (thousands of chapters, gzip), library database 36 MB (mostly cached chapter lists), cover cache 70 MB (originals).

**Database rows (Postgres):**

- `novel`, `chapter_state`, `novel_setting`, `category`, `novel_category`, `repository`, `installed_plugin` without `code` (each device reinstalls plugins from their repositories).
- `book_folder`: every folder's id and name, so the `folder:<uuid>` source ids its novels carry mean the same on every device (ids are generated per device, so without this a second device's progress would point at a source it doesn't have). WebDAV folders sync the address and user name too; the password stays in each device's secure storage, entered once per device. Device folders sync without their location: another device shows "choose this folder on this device", keeping the id, and progress follows if the same EPUBs are there.
- `book_folder_volume` for synced folders: the parsed books. A second device whose listing matches a volume's size and modified time uses the parsed book instead of downloading the whole EPUB to parse it (one series was 370 MB).
- **Proposed, to confirm when sync is built:** history of novels outside the library syncs (it's only `chapter_state` plus a thin `novel` row, and History would look broken without it); plugin settings sync, taken from `plugin_storage` by the keys the plugin declares (`pluginSettings`), since the rest of that storage can hold tokens; settings sync by a deny-list of device-specific keys rather than an allow-list, so new settings sync unless marked device-only.

**Object storage (Supabase Storage), library novels:**

- **Chapter lists**, one compressed snapshot per novel, uploaded when its content hash changes. Not row by row: a refresh replaces the whole local list, which would mark thousands of rows changed each time. The local `chapter` table stays as it is.
- **Chapter content:** downloaded and auto-saved chapters as their existing `.gz` files, with their images, from online sources and book folders alike.
- **Covers**, scaled to 600 px wide JPEG (see [covers](#covers)).

**The server copy is not tied to each device's downloads.** Freeing space on one device (storage cleanup, Delete read chapters, Delete auto-saved chapters) only deletes that device's copy; if those deletions synced, they would wipe the copy another device or a dead source depends on. The server copy is removed only when the novel is deleted, when it's removed explicitly, or when a volume is replaced by a newly parsed version. Other devices fetch a chapter from the server when it's opened (or downloaded), rather than mirroring everything; the order is local copy, then server copy, then the source.

**Device folders become readable everywhere:** a novel from a folder on one device can be read on another without copying the EPUB, for the chapters downloaded on the first device (the reader already reads a saved copy before touching the folder). On a device without the folder's location, update checks skip it quietly, like a WebDAV server away from home; a chapter without a saved copy says it's only available on the device that has the folder.

**Not synced:** credentials (`site_session`, `plugin_web_storage`, cookies, WebView data); plugin code; and caches that don't help read after a source dies: chapter lists of novels outside the library, `update_log`, `chapter_list_fetch`. EPUB files themselves are never uploaded: a folder's chapters reach the server as downloaded chapters.

### Covers

The full image is never shown. The largest place is a grid tile: about 210 dp on a phone (`gridColumns` targets 140 dp columns), so at most about 735 px on a 3.5× phone and about 550 px on the Fold's inner screen; on a 5120 px wide Windows window the 12-column cap makes tiles about 425 px. So covers are stored **600 px wide as JPEG** (quality around 85), never scaled up (user, Nov 30 2026), in the local cache as well as on the server. PNG would be roughly as big as the originals for photo-like covers. Encoding uses `package:image` (pure Dart, every platform) in a background isolate. Not built yet.

### Open: chapter images

Illustrations are where the server size goes: an illustrated light-novel EPUB can carry 5 to 20 MB of images per volume, against a few KB per chapter of text. To think through before building (user, Nov 30 2026):

- Whether to cap their size, and at what: the reader shows them at most full width, but may need room for zooming.
- Whether to re-encode: JPEG suits photos and painted art but blurs line art and text in images, and drops transparency; keeping originals avoids that at the cost of size. Animated GIFs.
- Whether images sync for every novel, or can be turned off per novel or overall.
- Storage limits and cost per user. Images are already keyed by a hash of their address or place in a book, which deduplicates them.

## Offline for long periods

The app is offline-first: every user action writes to the local database immediately and works with no connection, for as long as needed (e.g. a long flight).

- **Data changes need no explicit queue.** Because every row carries `updated_at`, the changes made while offline are exactly the rows changed since the last push. After any time offline, one sync pushes them in batches. Deletes are covered by tombstones. Repeated edits to the same row collapse to its latest state.
- **Network work** (downloads, library updates, chapter-list refreshes, plugin installs and updates, later translations) runs through an **in-memory job queue** (user decision, Nov 9 2026). It runs when the network is available, retries with backoff, coalesces duplicates, and shows what's pending. It doesn't survive an app restart. Instead, every job is **idempotent**, so re-running it after a restart is cheap and correct:
  - a bulk download skips chapters that are already downloaded, so re-requesting "download unread" resumes where it stopped
  - updates and refreshes simply check again

  **Library updates** (implemented in `app/lib/library/library_updater.dart`; user request, Nov 10 2026):
  - It refreshes each library novel's chapter list. New chapters (paths not seen at the last fetch) go to the local `update_log` table for the **Updates** tab, which groups them by day and novel.
  - Each source gets one chain of requests, one novel after another, so no site is hit in parallel. Sources run side by side. After 3 failures in a row a source's remaining novels are skipped.
  - A first fetch records nothing, and neither does a source that rewrote its chapter paths (almost none of the old chapters remain; every chapter would look new).
  - Skip rules: completed novels and novels you haven't started (both skipped by default). "Started" is the same test as the novel screen's Continue versus Start reading: a chapter marked read, or opened (`LibraryNovel.started`).
  - **Refresh on open** (user request, Nov 10 2026): opening a stored library novel shows its list at once, then refreshes it in the background if the automatic-update rules say it's due: automatic checks on, the skip rules allow it, and the list was last fetched longer ago than the interval. Errors only go to the log. A manual refresh (pull down, the refresh button) always fetches. "Last fetched" is recorded per novel in the local `chapter_list_fetch` table (schema v3); a local re-sort of the stored list doesn't count.
  - **Download new chapters** (off by default; user request, Nov 10 2026), applied wherever new chapters are found: a library update, a manual refresh or a refresh on open. after a novel's refresh, its new chapters go to the download queue, only for novels you've started (downloading chapters of something you haven't begun just fills the disk). Locked chapters are skipped. They're ordinary downloads. "Check for new chapters automatically" (off by default; every 1, 3, 6, 12 or 24 hours) runs when the app starts or comes back to the front and the last check is older than the interval (user, Nov 10 2026). Step 2's background checks are meant to use the same setting.
  - The foreground-service notification shows "Updating library · 12 of 40 · 5 new chapters" (downloads queued meanwhile are counted); tapping opens the Updates tab. If the app is in the background when it finishes, a "Library updated" notification opens the tab.
  - **Concurrency model** (user decision, Nov 10 2026): there is no shared connection limiter or priority system. Each *action* runs its requests in sequence: a download queue is one action however many chapters it holds, a library update is one chain per source, the reader loads its chapter and preloads one after another. Different actions run in parallel, so a reader or browse load never queues behind background work: per site, concurrent requests are just the number of active actions (a handful). A paged chapter list is fetched 3 pages at a time inside its action. Covers aren't limited either (they usually come from different hosts, and are cached on disk).
  - **If a source ever rate-limits us**, the answer is an optional delay between requests *within an action* (downloads, updates), set per source as an **app-side** setting. That's a different kind of setting from the plugin settings LNReader plugins declare (such as `hideLocked`): those are defined by the plugin's code, rendered from its declaration and read by the plugin; this one would be defined by the app, applied by the host to every plugin alike, and invisible to plugins. Not built: downloading ~3,000 chapters hasn't triggered any rate limiting, and the debug log records every error response, so it would show which site.
  - **Known limit:** all plugins share one worker, so a heavy parse (Wuxia World's chapter list, ~3 s on a phone) delays other plugin calls while it runs. A separate background worker would fix that; not done.
  - At app start the automatic check waits 8 s (so the first screen isn't competing); when coming back to the front, 3 s.
  - Refreshing also clears saved previews of chapters that got unlocked (see below).

  **Locked chapters** (user, Nov 10 2026): plugins mark chapters the account can't read with 🔒 in the name (Wuxia World, and a common LNReader plugin convention). Fetching one gives a preview, so it's never saved (not as read, not as a download; "Next N" counts them and reports them skipped). When a chapter-list refresh shows a chapter lost its 🔒 (unlocked on the site), any saved copy is deleted, so the full chapter is fetched next time. "Download again" (chapter long-press) re-fetches any saved chapter by hand.

  Chapter downloads (implemented in `app/lib/novel/download_queue.dart`): one chapter at a time; already-queued and already-downloaded chapters are skipped (a chapter saved as read is marked manual, not refetched); after 3 failures in a row a novel's remaining chapters are dropped, with a notice. "Next N" starts at the furthest chapter reached and takes unread, not-downloaded chapters.

  On Android, a foreground service (`DownloadService.kt`, type `dataSync`) runs while anything is queued. Its single notification shows the novel being downloaded ("12 of 100 · 1 more novel queued"); tapping it opens that novel, and Cancel cancels everything. Since downloads run one at a time, one notification rather than one per novel (user, Nov 9 2026). Who started the work decides how its result is shown (user, Nov 14 2026). **What you asked for** (a download from the novel screen, Update library, cancelling) shows its result as a snackbar, wherever you are; it is notified only if the app is in the background. **What the app started itself** (the automatic library check, automatic download of new chapters) is only a notification, with the app open too, and never a snackbar, so nothing lands over the reader. Each novel that finishes or stops gets its own notification that opens it; a library update that found new chapters gets one for the Updates tab; a batch you cancel is not notified. A Cloudflare prompt is a snackbar everywhere except in the reader, where the request just fails. The app-wide listener is `AppEventsListener`; the flag is `manual` on `DownloadQueue.enqueue` and `LibraryUpdater.run`. The service runs so the system doesn't kill the app mid-batch (user decision, Nov 9 2026: our own small service rather than a package). It stops with the app's task (swiping the app away stops downloads), asks for the notification permission on Android 13+ the first time, and stops itself at Android 15's daily data-sync limit. Desktop platforms don't need it; iOS has no equivalent.

  Persisting the queue can be added later if large batches (e.g. downloading thousands of chapters under a rate limit) being interrupted turns out to be annoying in practice.
- **Reading offline:** downloaded chapters, including those saved as you read, are available. Others show as unavailable until the connection returns.


- **Leading candidate: Supabase** (Postgres + auth + generated API + row-level security, good Flutter SDK). The alternative is Auth0; it would require building and hosting a separate API. Not decided.
- The app **never connects to Postgres directly** and never ships DB credentials.
- Sync scope: see [what syncs](#what-syncs-user-nov-30-2026). It replaced the earlier proposal, which left chapter content out as re-downloadable: a source can go dark, so it isn't.
- Proposed conflict rules: per-record `updated_at`, last write wins (including reading position); the `read` flag is sticky (read on either side stays read). Sync runs in the background in batches after local writes.
- Synced tables need stable UUIDs and tombstones; see [local data](local-data.md).
- Keep local export/import (JSON + optional downloaded files, zip) as a safety net. Optionally support importing LNReader backups.

## No network (airplane mode, no signal)

Decided with the user, Nov 10 2026. The app asks the system whether any network exists (`connectivity_plus`, behind `NetworkStatus`; nothing but the system's own change events: **no polling, no timers, no retry loops while offline**). Offline means the system reports no network at all; a captive portal or dead Wi-Fi still counts as online, and anything unexpected counts as online, so work is never blocked on a guess.

- **Requests** fail at once with "You're offline" instead of after DNS lookups and retries (about 4 s each).
- **Library updates:** a manual update says "You're offline: the library was not checked". The automatic check stays silent and runs when the network returns (a network-changed event schedules it, if it's due). A check where every attempt failed isn't recorded as a check, so the next one stays due (before this, an offline start pushed the next check back by the whole interval).
- **Refresh on open** is skipped; the stored chapter list shows.
- **Downloads** pause: queued chapters stay queued, nothing counts as failed, and the queue resumes on the network-changed event. A chapter interrupted by losing the network goes back to the front of the queue. The notification says "Waiting for connection".
- **Reading** downloaded and auto-saved chapters is unaffected.
- **Background checks while the app is closed** (not built yet) must use the platform's scheduler with a "network connected" constraint, so the system doesn't run the job in airplane mode; the app never polls for a connection.

## How sync works here (Nov 2026 discussion)

- **One user per local database.** The local tables carry no `user_id`. Each signed-in account gets its own database file (or the file is cleared on account switch). The server schema mirrors the local one plus `user_id`, filled in by the server from the auth token. Row-level security makes every query see only that user's rows.
- **"Sync" means keeping the device's copy and the server's copy of the same user's rows in agreement**, given that the app writes locally first (offline-first) and the same user may use several devices. It is not about copying other users' data.
  - **Push:** rows changed locally since the last successful push (tracked with a dirty flag or `updated_at`).
  - **Pull:** rows of this user changed on the server since the last pull (a server-side change timestamp or sequence).
  - **Merge:** per-record last-write-wins, including reading position; the `read` flag is sticky. Deletes are tombstones (`deleted_at`) so they propagate.
- **Two ways to implement it**, decided in phase 2:
  1. **Hand-rolled on Supabase:** push and pull through its API or RPC functions, with the merge rules above. No extra service and full control. The data is small and the rules are simple, so this is likely enough.
  2. **A sync engine** (e.g. PowerSync, ElectricSQL) between Postgres and the device's SQLite. You declare sync rules such as "rows where `user_id` = the signed-in user" and it streams changes down. Uploads go through a queue you write. More robust and real-time, but an extra service and more coupling. It works with drift.
- **Either way, the local schema is built sync-ready now** (cheap): UUID primary keys for synced tables, `updated_at`, `deleted_at`, and change tracking for pushes.
- **Using the app without an account** is local-only. On first sign-in, local data is merged into the new account.

## Schema migrations: local vs server

The two databases are migrated **separately**. They're related but not the same schema: the server has `user_id` and row-level security, and only holds the synced tables (no chapter cache, downloads or credentials).

- **Local (drift, on each device):** `schemaVersion` plus one upgrade step per version in `AppDatabase.migration`. The steps run when the app starts after an update, inside a transaction. A device may jump several versions, so every step must work from any older version. Each change ships with a schema snapshot (`packages/storage/drift_schemas/`) and a migration test from the previous snapshots. Downgrading the app isn't supported.
- **Server (Postgres):** versioned SQL migration files in the repo (e.g. `supabase/migrations/`), applied once when deployed, never by the app.
- **Keeping them compatible:** devices update at different times, so server changes follow **expand, then contract**:
  1. Add new columns or tables in a backward-compatible way (nullable or with defaults).
  2. Ship the app version that uses them.
  3. Remove old columns only once no supported app version still sends them.

  The sync protocol carries a version, and the server can reject app versions that are too old, with a prompt to update.
