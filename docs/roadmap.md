# Roadmap

Draft feature inventory by phase. The phasing is a proposal, not agreed.

## MVP

- Plugin host (all of [plugin host](architecture/plugin-host.md)), repository management (add/enable/disable/delete), available/installed plugins, install/update/uninstall, plugin settings.
- Browse a source: popular/latest, filters, search, infinite scroll. In-app WebView.
- Novel screen: details, chapter list (sort, filters downloaded/read/bookmarked incl. negated, paged chapter lists via `parsePage`), mark read/unread, mark previous read, bookmark, add to library, refresh.
- Library: categories, filters, grid/list display. Sort is done (title, last read, newest chapter found, unread, date added, total chapters; ascending/descending; setting `librarySort`; novels without a value sort last). Covers are one fixed shape (2:3) in library, browse and search; the title below takes the height it needs and rows are as tall as their longest title.
- Every error is logged (global search failures included, source `plugin`).
- Reader: WebView reader with one continuous scrolling column across chapters (previous and next preloaded), tap paging, "disable scrolling" setting, read-when-next-chapter-visible, themes, font/size/line height/align/padding, progress saving.
- Downloads: queue, download/delete chapters, offline reading. Chapters you open are saved through the same mechanism ("Save chapters as you read", on by default), compressed.
  - Done (0.1.4, user request): novel screen menu (next chapter / next 5 / next 10 / custom / unread / all / delete downloads), per-chapter download and delete, progress with cancel, and an Android foreground-service notification so batches keep running in the background. See [sync: offline](architecture/sync.md#offline-for-long-periods).
- History.

- Debug log (done in 0.1.2): session-only debug logging (resets on restart), warnings and errors always kept, secrets masked, viewer with filters and search, copy / share as file / save as on desktop. With debug logging on, each plugin call also logs a summary of its result (0.1.10, user request): chapter lists with 5 sample chapters spread through (first, ¼, ½, ¾, last, with path, group and number), chapter HTML length with its start and end, and browse/search counts with the first and last titles.

## Phase 2 (daily driver)

- Sync through the user's own storage (NAS share, cloud drive or folder; deferred until later; early versions are local-only, see [sync touchpoints](architecture/sync.md#where-sync-will-plug-in-touchpoints)).
- Global search across sources: done as part of library search (above). Later: search from the Browse tab, language filters.
- Library update: background/scheduled, smart skip rules (completed, unstarted, has unread), category include/exclude, update on launch, auto-download new chapters, refresh metadata. Updates tab.
  - **Step 1 done** (while the app is open): Update library (Library and Updates tabs, pull to refresh), "Check automatically" (off by default; every 1, 3, 6, 12 or 24 hours, when the app starts or comes back to the front and the last check is older than that), skip completed (on) and not-started (off) novels, and an Updates tab listing new chapters by day. **Step 3 done:** "Download new chapters" (off by default) queues the new chapters of novels you've started (locked ones skipped) as normal downloads. Step 2 (background checks while the app is closed, with notifications) is next.
  - Runs in the background and **notifies on new chapters** (user, Nov 9 2026). On Android this means scheduled background work (WorkManager), separate from the download service, which only runs while the app is alive.
- Library search (user, Nov 9 2026; done Nov 10 2026): a search icon on Library opens a search screen that filters the library as you type (title, custom title, author, artist). A "Search all sources" action (the main content when nothing matches, a footer otherwise) searches every installed source at once, each as its own action: results appear per source as they arrive (horizontal covers, "In library" marked), a failing source is listed with Retry, sources with no results are summarized. Tap a result to open the novel and add it from there.
- Finding a novel in sources you haven't installed (user, Nov 10 2026; built, not yet released):
  - After a global search, "Can't find it?" offers **Search N sources** with a language picker (default English). It searches every available source in that language that isn't installed or hidden. Each source is its own action; up to 8 run at once and the next starts as one finishes, with "Searched 34 of 80 sources" progress and Stop. Results appear per source ("(not installed)"); empty sources are only counted. **Failed sources are listed with their error**, the same row as in the regular search (Open in browser, to tell an app problem from a site problem; Retry), plus Hide, which asks for confirmation naming the source (Hide is a plain button everywhere: failed rows, result headers and the Available list; long press on an Available row asks too). Errors are shown in full, not truncated. Errors are logged too. A plugin that can't be downloaded from its repository (e.g. raw.githubusercontent.com) says so ("Couldn't download this source's plugin from its repository"), since the source's own site was never contacted.
  - Nothing is installed by searching: a plugin is downloaded and loaded for the search only, and unloaded again unless it has results.
  - Tapping a result opens a read-only **preview** (cover, author, status, genres, description, chapter count, first and latest chapter; "about N" for paged lists, estimated from the first and last page). **Add to library** asks to install the source (naming its repository), installs it, adds the novel and opens it. Open in browser is available too.
  - **Hide a source** (long press or the menu on an Available row): hidden sources go to the bottom of the Available list, grayed, with Restore, and are skipped by this search. Stored as setting `blockedSources`. Installed sources are unaffected.
  - Not done: scoping cookies to a plugin's own site (a plugin can request any URL with that URL's cookies). Judged not worth it for now (user, Nov 10 2026); revisit if repositories are ever shared or recommended.
- Uninstalling sources (user, Nov 10 2026): uninstalling asks first and names the library novels that come from the source (they stay, with progress and downloads; new chapters and undownloaded chapters need the source again). Removing the last library novel of a source asks whether to uninstall the source too.
- Novels whose source isn't installed (user, Nov 10 2026; uninstalled, or gone from its repository): library updates skip them and don't count them as failures or as attempts toward a source's failure limit; the summary says how many were skipped ("3 skipped, source not installed"). The quiet refresh on open does nothing. Errors say "This novel's source (id) isn't installed." instead of a raw error. Library covers show a small unlink icon. Downloaded and auto-saved chapters still read normally.
- Cloudflare solver (user, Nov 10 2026; built, not yet released): optional Byparr address in Settings > Network, used for GET requests blocked by a Cloudflare check; details in [web view: Cloudflare solver](architecture/webview.md#cloudflare-solver-byparr). Hosts that needed it are remembered for 15 minutes, and the web view prompt can be skipped while the solver is unreachable. Still open: a hidden-WebView fallback that works away from home and for POST.
- No network (user, Nov 10 2026; built, not yet released): requests fail at once with "You're offline"; automatic checks and refresh on open are skipped; downloads pause and resume by themselves; a check where everything failed no longer counts as done. Event-driven, no polling. See [sync: no network](architecture/sync.md#no-network-airplane-mode-no-signal).
- Edge to edge (user, Nov 10 2026): the app draws under the system navigation bar. A scrolling screen with its own padding, or a CustomScrollView, doesn't add the bar's inset by itself, so the end of the list sat under it (global search, preview, library search, browse, novel). `BottomInset` / `SliverBottomInset` add it (zero where a bottom bar already accounts for it); use them on any new scrolling screen that isn't a plain ListView.
- Categories and novel details (user, Nov 10 2026; built, not yet released):
  - **Library:** once a category exists, a row of chips at the top: All, Default (novels in no category), then the categories. The choice is remembered (setting `libraryCategory`); long press a category chip to edit or delete it. Novels you add go to Default.
  - **Hide from All** (user, Nov 11 2026): long press All to choose categories it leaves out (e.g. Dropped). A novel in any hidden category is left out of All, even if it's also in another one (the same rule as skipping updates); the category's own view and Default are unaffected, and library search still finds them. All shows a "hidden" icon while it hides something, and the Categories screen marks them "hidden from All". Setting `libraryAllHidden`.
  - **Edit novel** (in the novel screen's ⋮ menu, with Refresh and Open in browser; the bar keeps only jump to chapter and download, plus a spinner while refreshing): a title instead of the source's, a cover from an **image address** (fetched and cached like any cover; nothing else is stored, so "Clear cover cache" refetches it), and categories in one field: chosen ones as chips with the typing area after them, suggestions below (existing ones, and "New: name"; created on Save, and a name that matches an existing one chooses it). No reset buttons: a blank field is the reset. Blank title or cover goes back to the source's. Categories are only for library novels.
  - **Novel screen header:** the novel's categories as one line under status and source (label icon, your category order; not chips, so they aren't confused with the source's genres). At most two lines: if they don't all fit, as many as fit plus "+N"; one very long name is cut with "…". Just text: categories are edited on the Edit screen. Nothing shows for a novel in Default.
  - **Categories screen** (label icon in the Library app bar): add, rename, drag to reorder, delete (asks first; "Deleting a category does not affect its novels"), and **Skip library updates** per category. A novel is skipped if it is in at least one such category (so Dropped or Archive wins); manual refresh on the novel screen still fetches. Schema v4 adds `category.exclude_from_updates`.
  - Not built: cover search (Google Custom Search with the user's own key, AniList), author and description overrides, multi-select to assign categories.
- Logged-in sources (user, Nov 18 and 20 2026): session mirroring is decided and built, with renewal of an expired login during library updates and when reading, and a notification, a novel banner, a reader card and a Sources line when it can't be renewed (see [priority plugins](priority-plugins.md#status-nov-20-2026)).
- Source health (user, Nov 9 2026): detect when an installed source stops working, e.g. after the site or the plugin repository changes. Approach not decided; see [open decisions](open-decisions.md#scope).
- Reader extras (reviewed with the user, Nov 10 2026; not built yet):
  - Done: fullscreen; custom colors (presets plus background, text and accent overrides, so saving named themes is dropped).
  - To build, in this order: **keep screen on** (not implemented; setting, on by default), **find/replace/remove text rules** (junk lines in translated novels; global and per source). Volume buttons, the keyboard and the mouse's back/forward buttons as page turns: done, see [reader: page-turn inputs](architecture/reader.md#page-turn-inputs).
  - Cut: paragraph spacing (pointless, user), battery/time (pointless, fullscreen can be turned off and the system bar shows them), swipe gestures (swipe scrolls; continuous cross-chapter scrolling replaces chapter swipes), tap to scroll (whole-page tap paging is better).
  - Low priority: auto-scroll.
- Inline images (user, Nov 11 2026; built): shown in the text (Always show / Show a link / Hide all, default always), saved with downloaded and saved chapters, long-press to enlarge; see [reader: images](architecture/reader.md#images). Local EPUB illustrations and covers use it too.
- Novel screen extras: multi-select, jump to chapter (done in 0.1.4), bulk download (done in 0.1.4), edit info, custom cover, scanlator filter, continue reading.
- Library extras: badges, novels per row, multi-select actions, incognito mode, downloaded-only mode.
- Local export/import, download cooldown, user agent setting, data management (clear updates).
- Storage manager (done in 0.1.8, user request): Settings > Downloads > Storage shows space by kind (downloaded, saved as you read, covers, database) and by novel; (a limit for saved chapters existed from 0.1.8 and was removed Nov 11 2026: novels are small, a 7,000-chapter novel is under 10 MB, and "Save chapters as you read" can be switched off); delete auto-saved chapters, delete read chapters, clear cover cache; per title (any novel with stored chapters or reading progress, with its source): delete its chapters, reset reading progress (read marks, positions, History; bookmarks and downloads kept, user request Nov 10 2026); startup cleanup of stray files and missing entries; saved-as-read chapters of novels not in the library are removed after 30 days unused, and a second switch, "Also for novels not in your library" (off by default, user request Nov 11 2026), stops previews being saved at all.
- App theming (Material You on Android, dark/AMOLED), i18n scaffolding.
- Desktop notifications (with the first Windows build): "downloads finished" notifications on Windows/macOS/Linux via `flutter_local_notifications` (desktop only; Android keeps its own service), tapping opens the novel. Optionally download progress on the Windows taskbar button.

## Phase 3

- TTS: see [text to speech](architecture/tts.md). **Built** (Nov 22 2026): Microsoft's online voices with the system voice as fallback, highlighting and following, navigation, continuing into saved chapters, settings, pronunciations. **Next:** background play and media controls (Android and Windows), reusing fetched audio when navigating, sleep timer.
- EPUB: reading a folder of EPUBs as novels with volumes (user, Nov 11 2026; built for one folder on the device): see [book folders](architecture/book-folders.md). Several book folders, on the device or a WebDAV server (user, Nov 28 2026), are planned there. Exporting novels as EPUB comes later.
- Source migration.
- Trackers: AniList, MyAnimeList.
- Custom CSS/JS snippets (global and per plugin), bionic reading, reader search.
- Footnote popups and two-way footnote links.
- Possibly highlights and notes (would reuse text anchors). Scope not decided.
- Reading time tracking with inactivity timeout, stats screen, genre taxonomy.
- Share receiver / deep links (`lnreader://repo/add`-style repo add, open novel from shared URL).
- DNS-over-HTTPS.

## Ideas (not planned)

- [Reading companion](ideas/reading-companion.md): spoiler-safe "who is this?" cards, re-introduction hints and in-novel search from a local mention index, with optional AI Q&A and recaps grounded in already-read chapters.

- [Web recipes and translation](ideas/web-recipes-and-translation.md): no-code sources that drive a hidden browser (click language buttons, extract text), plus paragraph-aligned translation with a per-novel proper-noun glossary.

## Deferred / probably cut

Kitsu and MangaUpdates trackers, AniList/MAL discover pages, Google Drive and self-hosted backup (replaced by sync), crash-log sharing, in-app update checker (until there is a release channel).
