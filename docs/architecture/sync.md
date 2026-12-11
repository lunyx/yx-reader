# Sync

> **Status: deferred** (user, Nov 9 2026). Early versions are local-only. The local data is built sync-ready, and the touchpoints below record where sync will plug in.
>
> **Sync goes through storage the user already has, not a server of ours** (user, Dec 11 2026): a sync folder on a NAS share (SMB), a cloud drive (Google Drive, OneDrive, Dropbox) or a local folder. No backend to host, no API to build, no accounts, and each user's storage is their own. This replaces the earlier plan of a Postgres backend (Supabase). Which storage comes first is open; see [storage backends](#storage-backends).

## Where sync will plug in (touchpoints)

Keep this list current as features are built:

| Area | What's already in place | What sync adds |
|---|---|---|
| Synced tables: `novel`, `chapter_state`, `novel_setting`, `category`, `novel_category`, `repository`, `installed_plugin` (minus `code`), `setting` (an allowlist of keys) | UUID or natural keys; every DAO write stamps `updated_at`; removals are tombstones (`deleted_at`) | **Push:** rows with `updated_at` after the last-pushed watermark, written as this device's next change file. **Pull:** the other devices' change files not merged yet. The watermarks (pushed, and merged per other device) go in a small `sync_state` table. See [how it works](#how-it-works). |
| Merge rules | `read` sticky, position last-write-wins (see [local data](local-data.md)) | Applied when pulled rows meet local rows |
| Tombstones | Kept forever for now; cleanup doesn't purge them | Purge once every active device has merged them (see [compaction](#compaction-and-tombstones)) |
| Joining | Single local database | No accounts: connecting a device to a sync folder merges its local data into the folder's. Disconnecting keeps the local data. |
| Plugins on a new device | `installed_plugin` keeps the list; code is device-local | After pulling the list, reinstall each plugin from its repository |
| Scope | Decided, see [what syncs](#what-syncs) | `book_folder` and `book_folder_volume` become synced tables (they need `updated_at`/`deleted_at`); chapter-list snapshots, chapter content and covers go to the sync folder as files |
| Settings | `setting` table | Allowlist of keys that sync (reader preferences yes; device-specific ones no) |

## What syncs

Sync is also the backup (user, Nov 30 2026). The test: **after losing a device, or a source going dark, another device can still read what you had.** That puts more in the sync folder than the reading-state rows: anything that can't be fetched again once a source is gone. Since the storage is the user's own, **the user decides how much of that goes in** (user, Dec 11 2026): space is theirs, not a cost of ours. Sizes from the user's phone (Nov 30 2026) for scale: downloaded and auto-saved chapters 13 MB (thousands of chapters, gzip), library database 36 MB (mostly cached chapter lists), cover cache 70 MB (originals).

**Always: reading state** (small; in the change files, see [how it works](#how-it-works)):

- `novel`, `chapter_state`, `novel_setting`, `category`, `novel_category`, `repository`, `installed_plugin` without `code` (each device reinstalls plugins from their repositories).
- `book_folder`: every folder's id and name, so the `folder:<uuid>` source ids its novels carry mean the same on every device (ids are generated per device, so without this a second device's progress would point at a source it doesn't have). WebDAV folders sync the address and user name too; the password stays in each device's secure storage, entered once per device. Device folders sync without their location: another device shows "choose this folder on this device", keeping the id, and progress follows if the same EPUBs are there.
- `book_folder_volume` for synced folders: the parsed books. A second device whose listing matches a volume's size and modified time uses the parsed book instead of downloading the whole EPUB to parse it (one series was 370 MB).
- **Proposed, to confirm when sync is built:** history of novels outside the library syncs (it's only `chapter_state` plus a thin `novel` row, and History would look broken without it); plugin settings sync, taken from `plugin_storage` by the keys the plugin declares (`pluginSettings`), since the rest of that storage can hold tokens; settings sync by a deny-list of device-specific keys rather than an allow-list, so new settings sync unless marked device-only.

**Chosen by the user: content of library novels** (files; each kind can be turned off; proposed defaults in brackets):

- **Chapter content** (on): downloaded and auto-saved chapters as their existing `.gz` files, from online sources and book folders alike.
- **Chapter lists** (on): one compressed snapshot per novel, written when its content hash changes. Not row by row: a refresh replaces the whole local list, which would mark thousands of rows changed each time. The local `chapter` table stays as it is.
- **Covers** (on): scaled to 600 px wide JPEG (see [covers](#covers)).
- **Chapter images** (on): see [open: chapter images](#open-chapter-images).

The choice is a synced setting, so every device uploads the same kinds.

**The sync folder's copy is not tied to each device's downloads.** Freeing space on one device (storage cleanup, Delete read chapters, Delete auto-saved chapters) only deletes that device's copy; if those deletions synced, they would wipe the copy another device or a dead source depends on. The sync folder's copy is removed only when the novel is deleted, when it's removed explicitly, when a volume is replaced by a newly parsed version, or when the user turns that kind of content off (after asking). Other devices fetch a chapter from the sync folder when it's opened (or downloaded), rather than mirroring everything; the order is local copy, then sync folder, then the source.

**Device folders become readable everywhere:** a novel from a folder on one device can be read on another without copying the EPUB, for the chapters downloaded on the first device (the reader already reads a saved copy before touching the folder). On a device without the folder's location, update checks skip it quietly, like a WebDAV server away from home; a chapter without a saved copy says it's only available on the device that has the folder.

**Not synced:** credentials (`site_session`, `plugin_web_storage`, cookies, WebView data, the sync folder's own login); plugin code; and caches that don't help read after a source dies: chapter lists of novels outside the library, `update_log`, `chapter_list_fetch`. EPUB files themselves are never uploaded: a folder's chapters reach the sync folder as downloaded chapters.

### Covers

The full image is never shown. The largest place is a grid tile: about 210 dp on a phone (`gridColumns` targets 140 dp columns), so at most about 735 px on a 3.5× phone and about 550 px on the Fold's inner screen; on a 5120 px wide Windows window the 12-column cap makes tiles about 425 px. So covers are stored **600 px wide as JPEG** (quality around 85), never scaled up (user, Nov 30 2026), in the local cache as well as in the sync folder. PNG would be roughly as big as the originals for photo-like covers. Encoding uses `package:image` (pure Dart, every platform) in a background isolate. Not built yet.

### Open: chapter images

Illustrations are where the size goes: an illustrated light-novel EPUB can carry 5 to 20 MB of images per volume, against a few KB per chapter of text. With the user's own storage, size is their choice rather than our cost, and images can be turned off (see [what syncs](#what-syncs)). Still to decide before building:

- Whether to cap their size, and at what: the reader shows them at most full width, but may need room for zooming.
- Whether to re-encode: JPEG suits photos and painted art but blurs line art and text in images, and drops transparency; keeping originals avoids that at the cost of size. Animated GIFs.
- Images are already keyed by a hash of their address or place in a book, which deduplicates them.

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

## No network (airplane mode, no signal)

Decided with the user, Nov 10 2026. The app asks the system whether any network exists (`connectivity_plus`, behind `NetworkStatus`; nothing but the system's own change events: **no polling, no timers, no retry loops while offline**). Offline means the system reports no network at all; a captive portal or dead Wi-Fi still counts as online, and anything unexpected counts as online, so work is never blocked on a guess.

- **Requests** fail at once with "You're offline" instead of after DNS lookups and retries (about 4 s each).
- **Library updates:** a manual update says "You're offline: the library was not checked". The automatic check stays silent and runs when the network returns (a network-changed event schedules it, if it's due). A check where every attempt failed isn't recorded as a check, so the next one stays due (before this, an offline start pushed the next check back by the whole interval).
- **Refresh on open** is skipped; the stored chapter list shows.
- **Downloads** pause: queued chapters stay queued, nothing counts as failed, and the queue resumes on the network-changed event. A chapter interrupted by losing the network goes back to the front of the queue. The notification says "Waiting for connection".
- **Reading** downloaded and auto-saved chapters is unaffected.
- **Background checks while the app is closed** (not built yet) must use the platform's scheduler with a "network connected" constraint, so the system doesn't run the job in airplane mode; the app never polls for a connection.

## How it works

Proposed (user, Dec 11 2026); details settle when sync is built.

**Plain storage, so every file has one writer.** A NAS share or a cloud drive has no transactions or locks, and two devices may sync at the same moment. So no file is ever written by two devices:

- **Each device writes only its own change files.** A push writes the rows changed since the last push (whole rows, with `updated_at` and tombstones) as the device's next numbered file. Repeated edits to a row collapse to its latest state, so a push after weeks offline is still one file.
- **A pull reads the other devices' change files** it hasn't merged yet and applies the merge rules: per row, last write wins by `updated_at` (including reading position); `read` stays set once either side set it; tombstones delete.
- **Content files are written once.** Their names come from a hash of what's in them, so a changed chapter or list is a new file, never an overwrite, and two devices saving the same chapter write the same file.
- **A file appears only when complete.** Upload under a temporary name, then rename; readers ignore temporary names. (Cloud APIs create a file in one step, which serves the same purpose.)

Layout (proposed):

```
yx-sync/
  format.json                  format version
  devices/<device-id>/
    device.json                name, platform, app version, last sync, how far it has merged each device
    snapshot-<n>.jsonl.gz      full state as of change n (see compaction)
    changes-<n>.jsonl.gz       rows changed since change n-1
  content/<novel-id>/
    chapters/<hash>.gz
    lists/<hash>.json.gz
    covers/<hash>.jpg
  images/<hash>
```

- **No accounts.** A sync folder belongs to one person; every device pointed at it is theirs. Connecting a device merges its local data into the folder's (the same merge rules); disconnecting keeps the local data. Using the app without sync is local-only.
- **When it syncs:** pull when the app starts or comes back to the front; push shortly after local changes (debounced) and when the app goes to the background; a manual "Sync now". No polling: storage that can't be reached (an SMB share away from home) is skipped quietly until the next trigger, like a book folder server. Changes from another device show up on the next pull, not instantly; for one person moving between devices that's enough.
- **Clock skew:** last write wins compares device clocks. Mitigation: a device never writes an `updated_at` older than the newest it has merged for that row (a hybrid logical clock), so a slow clock can't make a new edit lose.

### Compaction and tombstones

Change files pile up, and a new device shouldn't replay years of them. Now and then a device writes a snapshot of its full merged state, then deletes its own change files once every active device has merged past them (each device records how far it has merged in its `device.json`). A new device reads the newest snapshot, then the change files after it. Tombstones are purged the same way. A device not seen for a long time (proposed: 6 months) stops counting as active; if it comes back, it re-joins as a new device would, merging its local data.

## Storage backends

Behind one small interface (list, read, write, rename, delete), one backend per kind of storage. The design above works on all of them.

| Backend | For the user | For us |
|---|---|---|
| **NAS over SMB** | The share's address, user name and password, as they already use it. Reachable only at home (or over a VPN): the phone syncs once it's back on home Wi-Fi, which offline-first handles. | **Windows:** almost free; `dart:io` opens `\\nas\share\...` paths (and mapped drives) directly. **Android:** a native SMB client (smbj or jcifs-ng) behind a platform channel. |
| **Google Drive, OneDrive, Dropbox** | Sign in; nothing to set up. Works anywhere. | An OAuth app registration per provider, with an app-only folder so the app sees none of the user's other files and needs no sensitive permission: Drive's `appDataFolder` or `drive.file`, OneDrive's app root, Dropbox's app folder. Dropbox needs production approval past 50 users. Drive allows two files with the same name, so files are tracked by id. |
| **Local folder** (desktop) | Pick a folder. Covers the Drive, OneDrive and Dropbox desktop apps, Syncthing and mapped network drives. | Almost free. Not on Android: Drive's Android app doesn't offer folder access to other apps. |
| **WebDAV** | An address and a login, on a server set up for it with write access (advanced). | The client exists (book folders); it gains writes (`PUT`, `MKCOL`, `MOVE`, `DELETE`). |

WebDAV was considered as the first backend and rejected (user, Dec 11 2026): it needs a WebDAV server set up with admin access, which isn't how most people reach their NAS or cloud. **Which comes first is open:** SMB plus local folders (the user's own setup; Windows nearly free) or Google Drive (the widest reach).

### Credentials

- **Never write without a login.** Setting up a sync folder requires credentials (an SMB login, a provider sign-in). The app checks the folder is writable by writing and deleting a test file, and says plainly when the login is wrong or the folder is read-only.
- Passwords and OAuth tokens stay in each device's secure storage, never in the sync folder or the synced settings.
- On a NAS, sync should use its own account with access to the sync folder only, separate from any account used for book folders (which can stay read-only).
- **Optional encryption** of the sync folder's files could come later, for cloud drives; not planned for a first version.

### Safety net

Keep local export/import (JSON + optional downloaded files, zip) independent of sync. Optionally support importing LNReader backups.

## Format versions

- **Local database (drift, on each device):** `schemaVersion` plus one upgrade step per version in `AppDatabase.migration`. The steps run when the app starts after an update, inside a transaction. A device may jump several versions, so every step must work from any older version. Each change ships with a schema snapshot (`packages/storage/drift_schemas/`) and a migration test from the previous snapshots. Downgrading the app isn't supported.
- **Sync files:** `format.json` holds the folder's format version, and each change file the version that wrote it. Devices update at different times, so changes follow **expand, then contract**: add fields that older versions ignore; remove one only once no supported app version still needs it. A device whose app is too old for the folder's format stops syncing and asks for an update; it never writes an older format into a newer folder.
