# Local data

> **Status: proposal.** Nothing on this page has been decided. Confirm with the user before building on it; see [open decisions](../open-decisions.md).

Proposal: SQLite as the source of truth.

- Candidate: **drift** with `NativeDatabase.createInBackground` (DB off the UI isolate) and **WAL mode**.
- **Batch writes in transactions** (e.g. all new chapters for a novel in one transaction). Never do per-row inserts in loops outside a transaction.
- Parallelize the **network** work (library updates, global search) with a global concurrency limit (default ~5 to 10) plus a lower per-site limit. The DB is not the bottleneck; unbatched writes and blocking work on the UI thread were LNReader's problem.
- App must work fully offline. No user-facing action waits on the server.
- If drift is chosen, all DB access goes through drift DAOs; no raw SQL in UI code.

## Data model

Port from `src/database/schema` in the [reference source](../overview.md#reference-source). Keep columns compatible where practical so LNReader backups can be imported.

- `novel`: path, pluginId, name, cover, summary, author, artist, status, genres, inLibrary, isLocal, totalPages, chaptersDownloaded, chaptersUnread, totalChapters, lastReadAt, lastUpdatedAt
- `chapter`: novelId, path, name, releaseTime, bookmark, unread, readTime, isDownloaded, updatedTime, chapterNumber, page, position, progress, scanlator, timeSpent
- `category` (name, sort), `novel_category` (novelId, categoryId), `repository` (url, enabled)

For [sync](sync.md), the proposal is to add stable UUIDs and `updated_at` / `deleted_at` (tombstones) to synced tables rather than relying on autoincrement ids.
