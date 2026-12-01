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
| `chapter_state` | Per chapter the user touched: `novel_id`, `chapter_path`, `read`, `bookmark`, position (text anchor, below), `last_read_at`, `time_spent`. Keyed by path, not by a cache row, so refreshing the chapter list can't clobber it, and state survives when a source drops a chapter. **"Continue reading" is derived**, with no separate table, so it can't drift from per-chapter state (`LibraryDao.continueChapter`). It's the **furthest** chapter opened, in source order, resuming at its position, so peeking back at an earlier chapter doesn't move it (user, Nov 9 2026). If chapters **marked read** go further (e.g. read on the site), it's the chapter after the furthest read one. With neither, the button says "Start reading" (user, Nov 10 2026). "Next N" downloads start from the same chapter. This replaces LNReader's key-value `lastRead`. |
| `category`, `novel_category` | As LNReader, with UUIDs |
| `novel_settings` | Per-novel preferences (chapter sort/filter, reader overrides). Replaces LNReader's key-value store. |
| `repository`, `installed_plugin` | Plugin repositories and the installed plugin list (code is re-downloaded, not synced) |

**Source cache and device-local data (not synced):**

| Table | Holds |
|---|---|
| `chapter` | The source's chapter list per novel: path, name, number, volume, page, position, release time, scanlator. Replaced wholesale on refresh, in one batched transaction. Order is the source's, except that chapter **groups** named like side stories (extras, specials, bonus, afterword) go after the main story (user, Nov 10 2026; Wuxia World lists "Side Stories" first). Chapter titles aren't used for this. The `number` field isn't always the chapter number (Wuxia World uses the list position), so jump-to-chapter prefers "Chapter N" in the title. |
| `download` | Downloaded chapters: novel, chapter path, file location, size, time |
| `plugin_storage` | Plugins' `@libs/storage` items and captured web storage (credentials stay on the device) |
| `update_log` | New chapters found by library updates (the Updates tab) |

**No separate key-value store.** LNReader keeps "continue reading" and per-novel settings in MMKV, a key-value store. That was a React Native convenience for synchronous reads, not a speed requirement: these are single-row lookups that SQLite answers in microseconds. Here everything lives in the database (`novel_settings`, and app settings in a `setting` table), which gives one backup, one sync path and one place to migrate.

**History** stays derived (latest `last_read_at` per novel), as in LNReader. A separate reading-session table can be added later for stats.

**Unread/downloaded counts** come from queries with indexes, not stored counters that can drift out of sync.

### Positions in the text (reading progress, bookmarks, highlights, notes)

One representation, a **text anchor**, is used for every place in a chapter: where you stopped, an in-chapter bookmark, the start and end of a highlight or note, or a link target.

It must survive four things:
- **Layout changes:** font, width, folding, rotation, page vs scroll mode.
- **Devices:** phone vs desktop, through sync.
- **Small changes to the chapter's HTML:** a site edit, an ad block inserted at the top, a plugin update that changes markup, a re-download.
- **Migration:** the same chapter from a different source, with slightly different text.

A paragraph index alone fails the third and fourth: one extra element at the top shifts every index. So an anchor combines several cues, the same approach as the W3C Web Annotation model and Hypothesis:

| Field | What it is | Used for |
|---|---|---|
| `o` | Character offset into the chapter's **normalized text**: visible text of the sanitized chapter, whitespace collapsed, ignoring our own injected UI | Fast, exact restore when the text is unchanged |
| `q` | A short quote around the point: ~32 characters before and after (and the selected text, for ranges) | Re-finding the spot by fuzzy search when the text changed, or after migration |
| `n` | Total normalized length when saved | Detecting changed text; a fraction (`o / n`) if one is ever needed |
| `v` | Format version | Changing the normalization later without breaking old anchors |

Restoring tries the offset first. If the quote no longer matches there, it fuzzy-searches for the quote. If that fails, it falls back to the fraction `o / n`. Anchors are ordered by `o`, if a "furthest" comparison is ever needed.

**No separate percentage column.** The chapter list shows read or unread (a checkmark, as LNReader does). The reader sets `read` itself when you reach the end. A fraction is derivable from `o / n` if a display ever wants it. LNReader backups, which only have a percentage, import as an anchor with just a fraction (no offset or quote) until the chapter is next opened.

**Stored as plain columns on `chapter_state`** (nullable until the chapter is opened). Each row is where you stopped in that chapter. The position is **last write wins**: re-reading a chapter from the top moves it back, so "continue reading" resumes where you actually are. The `read` flag is sticky: once read, it stays read until you unmark it.



| Column | Type | Example |
|---|---|---|
| `pos_offset` | INTEGER | `28927` |
| `pos_length` | INTEGER | `39994` |
| `pos_prefix` | TEXT (≤ 32 chars) | `'e elders trembled before his dao '` |
| `pos_suffix` | TEXT (≤ 32 chars) | `'heart. The young master smiled a'` |
| `pos_version` | INTEGER | `1` |

Plain columns rather than one JSON blob, so queries and sync merges are simple SQL. Roughly 100 bytes per chapter you've opened.

**Measured cost** (Nov 2026; 40k-character chapter, 400 paragraphs, desktop V8; expect a phone's WebView to be a few times slower):

| Step | Time |
|---|---|
| Database: load a chapter's position (one indexed row) | microseconds |
| Save: offset and quote at the top of the viewport | < 1 µs, plus a DOM hit-test; throttled to scroll idle, page turns and backgrounding |
| Restore, text unchanged: verify quote at the offset, find the paragraph | < 1 µs |
| Restore, text shifted (e.g. an ad inserted): exact search for the quote | ~8 µs |
| Restore, text edited near the spot: fuzzy search near the expected place | ~0.3 ms |
| Worst case, quote gone: whole-chapter fuzzy search, then fall back to the fraction | ~22 ms, rare |

Scrolling the DOM to the spot (a few ms) costs more than finding it.

**Later, not in the first build:** highlights, notes and in-chapter bookmarks would reuse the same anchor (a start and an end) in an `annotation` table. What we want from annotations isn't decided yet.

**Footnotes** are a reader feature built on the same footing, not stored data:
1. The reader detects footnote references in the chapter: in-page links (`<a href="#fn3">`), `<sup>` markers, and plain `[3]`-style markers matched to a notes list at the end.
2. It turns them into two-way links. Tapping a marker shows the note in a popup, with "jump to note" and a "back to where I was" link.

Links to a passage, from a note to a highlight, or as a shareable deep link (`…/chapter/<path>#<anchor>`), use the same anchor format.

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
4. In one transaction, re-key `chapter_state` to the new paths. **Unmatched state is kept**, marked as orphaned, rather than deleted, and the previous binding is recorded so the migration can be undone. Downloads can optionally be re-fetched from the new source.

## LNReader-compatible columns (for backup import)

Port from `src/database/schema` in the [reference source](../overview.md#reference-source). Keep columns compatible where practical so LNReader backups can be imported.

- `novel`: path, pluginId, name, cover, summary, author, artist, status, genres, inLibrary, isLocal, totalPages, chaptersDownloaded, chaptersUnread, totalChapters, lastReadAt, lastUpdatedAt
- `chapter`: novelId, path, name, releaseTime, bookmark, unread, readTime, isDownloaded, updatedTime, chapterNumber, page, position, progress, scanlator, timeSpent
- `category` (name, sort), `novel_category` (novelId, categoryId), `repository` (url, enabled)

For [sync](sync.md), the proposal is to add stable UUIDs and `updated_at` / `deleted_at` (tombstones) to synced tables rather than relying on autoincrement ids.
