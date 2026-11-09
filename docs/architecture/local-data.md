# Local data

> **Status: proposal.** Nothing on this page has been decided. Confirm with the user before building on it; see [open decisions](../open-decisions.md).

Proposal: SQLite as the source of truth.

- Candidate: **drift** with `NativeDatabase.createInBackground` (DB off the UI isolate) and **WAL mode**.
- **Batch writes in transactions** (e.g. all new chapters for a novel in one transaction). Never do per-row inserts in loops outside a transaction.
- Parallelize the **network** work (library updates, global search) with a global concurrency limit (default ~5 to 10) plus a lower per-site limit. The DB is not the bottleneck; unbatched writes and blocking work on the UI thread were LNReader's problem.
- App must work fully offline. No user-facing action waits on the server.
- If drift is chosen, all DB access goes through drift DAOs; no raw SQL in UI code.

## How LNReader does it (v2.1.4, for reference)

- **Tables:** `novel` (unique per plugin + path), `chapter` (unique per novel + path), `category`, `novel_category`, `repository`. Autoincrement ids.
- **Reading state is mixed into the chapter-list cache:** `chapter.unread`, `bookmark`, `readTime`, `progress`, `timeSpent`, `isDownloaded` sit on the same row as the source's chapter data, so refreshing the list and keeping user state are entangled.
- **"Continue reading" and per-novel settings aren't in the database.** They're in a separate key-value store (MMKV) keyed by plugin + path.
- **History** is derived: the most recent `readTime` per novel.
- **Progress** is an integer 0–100: the percentage scrolled (or page/total in page mode). It's only saved when it increases, and the chapter is marked read at ≥ 97 %. It's restored by scrolling to that percentage, which lands somewhere else after a font-size change and differs between devices of different widths.
- **Migration** (moving a novel to another source):
  1. Fetches the target novel and its chapters, and copies cover/metadata per the user's preference.
  2. Moves categories to the new novel, then **deletes the old novel and all its chapters**.
  3. Copies read/bookmark/progress chapter by chapter, matching on **chapter number** (parsed from the title if the plugin gives none) with a two-pointer walk.

  Chapters without numbers advance both sides blindly, which can misalign everything after them. State for chapters that don't match is lost, and so is `timeSpent`. "Continue reading" moves only if its chapter matched. Downloads are re-queued.

## Proposed data model

Principle: **keep what the source says separate from what the user did.** Source data is a cache that can be re-fetched and is never synced. User data is the valuable part: it's synced and survives refreshes and migrations.

**User data (synced; UUID ids, `updated_at`, `deleted_at`):**

| Table | Holds |
|---|---|
| `novel` | A library entry: current source binding (`plugin_id`, `path`), `in_library`, added time, user overrides (custom title/cover), cached display metadata (name, cover, author, status, genres, summary) |
| `chapter_state` | Per chapter the user touched: `novel_id`, `chapter_path`, `read`, `bookmark`, `progress` (0–1, furthest wins), `anchor` (see below), `read_at`, `time_spent`. Keyed by path, not by a cache row, so refreshing the chapter list can't clobber it, and state survives when a source drops a chapter. |
| `reading_position` | "Continue reading" per novel: chapter path + anchor + time. Last write wins: re-reading an earlier chapter moves it back, unlike per-chapter progress. Replaces LNReader's key-value `lastRead`. |
| `category`, `novel_category` | As LNReader, with UUIDs |
| `novel_settings` | Per-novel preferences (chapter sort/filter, reader overrides). Replaces LNReader's key-value store. |
| `repository`, `installed_plugin` | Plugin repositories and the installed plugin list (code is re-downloaded, not synced) |

**Source cache and device-local data (not synced):**

| Table | Holds |
|---|---|
| `chapter` | The source's chapter list per novel: path, name, number, volume, page, position, release time, scanlator. Replaced wholesale on refresh, in one batched transaction. |
| `download` | Downloaded chapters: novel, chapter path, file location, size, time |
| `plugin_storage` | Plugins' `@libs/storage` items and captured web storage (credentials stay on the device) |
| `update_log` | New chapters found by library updates (the Updates tab) |

**No separate key-value store.** LNReader keeps "continue reading" and per-novel settings in MMKV, a key-value store. That was a React Native convenience for synchronous reads, not a speed requirement: these are single-row lookups that SQLite answers in microseconds. Here everything lives in the database (`reading_position`, `novel_settings`, and app settings in a `setting` table), which gives one backup, one sync path and one place to migrate.

**History** stays derived (latest `read_at` per novel), as in LNReader. A separate reading-session table can be added later for stats.

**Unread/downloaded counts** come from queries with indexes, not stored counters that can drift out of sync.

### Reading progress

**One source of truth per chapter: the `anchor`**, meaning where you are **in the text**, not on the screen. It's the index of the block element (paragraph) at the top of the viewport plus a character offset within it, computed by the reader's JS. Restoring scrolls to that paragraph, so the position survives font-size changes, rotation, page vs scroll mode, and moving between devices through sync. Anchors are ordered (paragraph, then offset), so "furthest wins" merging compares anchors directly.

Alongside it, the reader stores `progress`, a fraction **derived from the anchor at save time** (block index / total blocks). It's never set on its own. It exists so the chapter list can show "45 %" and apply the "read" threshold without loading the chapter's text. LNReader backups only have a percentage: those import as `progress` with no anchor, and the reader falls back to the fraction until the chapter is next opened.

**Live layout changes** (folding or unfolding a foldable, rotating, resizing a desktop window, changing font size) use the same anchor:

1. The reader keeps the current anchor up to date while you read.
2. On any resize or reflow, it re-lays out the text.
3. It scrolls back to the anchored paragraph, to the exact line holding the anchor's character offset (measured with a DOM `Range`), or in page mode jumps to the page containing it.

The line you were reading stays at the top whether the screen gets narrower or wider. With LNReader's percentage, unfolding a Fold mid-chapter jumps you elsewhere, because the same percentage maps to different text at a different width.

### Migration (moving a novel to another source)

Migration **re-binds** the library entry to the new source instead of deleting it. The `novel` id, categories, settings and history stay put.

1. Fetch the target's chapter list.
2. **Match chapters**, in order of confidence:
   1. Same (volume, number), using the plugin's `chapterNumber` or a parsed one. Volume matters because numbering often restarts per volume.
   2. Normalized title similarity.
   3. Relative order, only within a gap bounded by matched chapters.
3. **Summarize, don't list.** Novels can have thousands of chapters, so the confirmation screen shows counts and exceptions only:
   - matched chapters, e.g. "2,166 of 2,170 matched"
   - where "continue reading" lands, with the chapters just around it on both sides, the place that matters most
   - read or bookmarked chapters with no match, collapsed, expand to see them
   - chapters that exist only in the new source

   **If the match is clean** (every read or bookmarked chapter matched, and "continue reading" maps to the same chapter number), it shows a one-line summary with *Migrate*, and no review is needed.
4. In one transaction, re-key `chapter_state` and `reading_position` to the new paths. **Unmatched state is kept**, marked as orphaned, rather than deleted, and the previous binding is recorded so the migration can be undone. Downloads can optionally be re-fetched from the new source.

## LNReader-compatible columns (for backup import)

Port from `src/database/schema` in the [reference source](../overview.md#reference-source). Keep columns compatible where practical so LNReader backups can be imported.

- `novel`: path, pluginId, name, cover, summary, author, artist, status, genres, inLibrary, isLocal, totalPages, chaptersDownloaded, chaptersUnread, totalChapters, lastReadAt, lastUpdatedAt
- `chapter`: novelId, path, name, releaseTime, bookmark, unread, readTime, isDownloaded, updatedTime, chapterNumber, page, position, progress, scanlator, timeSpent
- `category` (name, sort), `novel_category` (novelId, categoryId), `repository` (url, enabled)

For [sync](sync.md), the proposal is to add stable UUIDs and `updated_at` / `deleted_at` (tombstones) to synced tables rather than relying on autoincrement ids.
