# Database schema (v1 proposal)

> **Status: implemented** in `packages/storage` (schema v1, Nov 9 2026), reviewed with the user. Implements the model in [local data](local-data.md). Shown as SQLite DDL; the code defines it with drift. Ids are UUID v7 (time-ordered).

Conventions:
- Times are `INTEGER` Unix milliseconds, UTC. Booleans are `INTEGER` 0/1.
- **Synced** tables get `updated_at`. Tables whose rows can be removed also get `deleted_at`: a removed row is kept as a tombstone so the deletion can sync. Synced rows use UUID or natural keys, never autoincrement ids.
- **Local** tables are device-only: caches, files, credentials.
- Out of v1, added when their features come: `annotation`, sync bookkeeping (`sync_state`), local EPUB novels. `update_log` came in **schema v2** (below).
- No job table: network work uses an in-memory queue of idempotent jobs (see [sync](sync.md#offline-for-long-periods)). A persisted `job` table is the fallback if long download batches need to survive restarts.

## Library (synced)

```sql
-- A novel you've opened or added, bound to its current source.
CREATE TABLE novel (
  id            TEXT PRIMARY KEY,          -- UUID
  plugin_id     TEXT NOT NULL,             -- current source binding…
  path          TEXT NOT NULL,             -- …(changes on migration)
  name          TEXT NOT NULL,             -- from the source
  cover         TEXT,
  summary       TEXT,
  author        TEXT,
  artist        TEXT,
  status        TEXT NOT NULL DEFAULT 'Unknown',
  genres        TEXT,                      -- JSON array of strings
  custom_name   TEXT,                      -- user overrides
  custom_cover  TEXT,
  in_library    INTEGER NOT NULL DEFAULT 0,
  added_at      INTEGER,                   -- when added to the library
  total_pages   INTEGER,                   -- chapter-list pages (parsePage plugins)
  fetched_at    INTEGER,                   -- last metadata/chapter refresh
  created_at    INTEGER NOT NULL,
  updated_at    INTEGER NOT NULL,
  deleted_at    INTEGER
);
CREATE UNIQUE INDEX novel_source ON novel(plugin_id, path) WHERE deleted_at IS NULL;
CREATE INDEX novel_library ON novel(in_library) WHERE deleted_at IS NULL;

-- What you did per chapter. Keyed by path so chapter-list refreshes can't touch it.
-- "Continue reading" = this novel's row with the latest last_read_at.
CREATE TABLE chapter_state (
  novel_id      TEXT NOT NULL REFERENCES novel(id) ON DELETE CASCADE,
  chapter_path  TEXT NOT NULL,
  read          INTEGER NOT NULL DEFAULT 0,   -- sticky in sync merges
  bookmark      INTEGER NOT NULL DEFAULT 0,
  pos_offset    INTEGER,                      -- text anchor (see local-data.md)
  pos_length    INTEGER,
  pos_prefix    TEXT,
  pos_suffix    TEXT,
  pos_version   INTEGER,
  last_read_at  INTEGER,
  time_spent_ms INTEGER NOT NULL DEFAULT 0,
  orphaned      INTEGER NOT NULL DEFAULT 0,   -- no match after a migration; kept, hidden
  updated_at    INTEGER NOT NULL,
  PRIMARY KEY (novel_id, chapter_path)
);
CREATE INDEX chapter_state_recent ON chapter_state(novel_id, last_read_at);
CREATE INDEX chapter_state_history ON chapter_state(last_read_at) WHERE last_read_at IS NOT NULL;

-- Per-novel preferences (chapter sort/filter, reader overrides), one row per
-- setting so each syncs and merges on its own, independent of the novel row.
CREATE TABLE novel_setting (
  novel_id      TEXT NOT NULL REFERENCES novel(id) ON DELETE CASCADE,
  key           TEXT NOT NULL,             -- e.g. 'chapter_sort', 'reader.font_size'
  value         TEXT NOT NULL,             -- JSON
  updated_at    INTEGER NOT NULL,
  PRIMARY KEY (novel_id, key)
);

CREATE TABLE category (
  id            TEXT PRIMARY KEY,          -- UUID; novels in no category show under "Default"
  name          TEXT NOT NULL,
  sort          INTEGER NOT NULL,
  exclude_from_updates INTEGER NOT NULL DEFAULT 0,  -- v4: library updates skip novels in it (Dropped, Archive)
  created_at    INTEGER NOT NULL,
  updated_at    INTEGER NOT NULL,
  deleted_at    INTEGER
);
CREATE UNIQUE INDEX category_name ON category(name) WHERE deleted_at IS NULL;

CREATE TABLE novel_category (
  novel_id      TEXT NOT NULL REFERENCES novel(id) ON DELETE CASCADE,
  category_id   TEXT NOT NULL REFERENCES category(id) ON DELETE CASCADE,
  updated_at    INTEGER NOT NULL,
  deleted_at    INTEGER,
  PRIMARY KEY (novel_id, category_id)
);
```

## Sources and settings (synced, except plugin code)

```sql
CREATE TABLE repository (
  url           TEXT PRIMARY KEY,          -- plugins.min.json URL
  enabled       INTEGER NOT NULL DEFAULT 1,
  added_at      INTEGER NOT NULL,
  updated_at    INTEGER NOT NULL,
  deleted_at    INTEGER
);

CREATE TABLE installed_plugin (
  plugin_id     TEXT PRIMARY KEY,
  repository_url TEXT,                     -- where it was installed from
  name          TEXT NOT NULL,
  version       TEXT NOT NULL,
  lang          TEXT,
  site          TEXT,
  icon_url      TEXT,
  code          TEXT NOT NULL,             -- plugin JS (~10–50 KB); device-local, not synced
  custom_js     TEXT,                      -- repo-provided reader snippets
  custom_css    TEXT,
  installed_at  INTEGER NOT NULL,
  updated_at    INTEGER NOT NULL,
  deleted_at    INTEGER
);

-- App settings (theme, reader defaults, user agent…), JSON values.
CREATE TABLE setting (
  key           TEXT PRIMARY KEY,
  value         TEXT NOT NULL,             -- JSON
  updated_at    INTEGER NOT NULL
);
```

## Device-local

```sql
-- The source's chapter list: a cache, replaced in one transaction on refresh.
CREATE TABLE chapter (
  id            INTEGER PRIMARY KEY,
  novel_id      TEXT NOT NULL REFERENCES novel(id) ON DELETE CASCADE,
  path          TEXT NOT NULL,
  name          TEXT NOT NULL,
  number        REAL,                      -- plugin's chapterNumber, or parsed from the name
  section       TEXT NOT NULL DEFAULT '1', -- v5 (was `page`): the source's section/volume name; '1' = none given
  position      INTEGER NOT NULL,          -- order of the whole list (after the side-stories rule); the only sort key
  release_time  TEXT,                      -- as given by the plugin
  scanlator     TEXT,
  UNIQUE (novel_id, path)
);
CREATE INDEX chapter_order ON chapter(novel_id, position);

-- Book folders (v8): folders of EPUBs on this device or a WebDAV server. The id is
-- also the source id. A WebDAV password is in the platform's secure storage, not here.
-- Migration 7 -> 8 turns the old `localSource` setting into the row 'local'.
CREATE TABLE book_folder (
  id        TEXT PRIMARY KEY,           -- 'local' or 'folder:<uuid v7>'
  name      TEXT NOT NULL,              -- shown as the source's name
  kind      TEXT NOT NULL,              -- 'device' | 'webdav'
  location  TEXT,                       -- path or Android folder URI, or https://…/
  display   TEXT,                       -- where it is, for people
  username  TEXT,                       -- webdav only; null = no login
  enabled   INTEGER NOT NULL DEFAULT 0,
  position  INTEGER NOT NULL
);

-- What a book folder last read of each EPUB (v7 as local_volume; renamed with folder_id in v8): fingerprint and parsed book.
CREATE TABLE book_folder_volume (
  folder_id    TEXT NOT NULL DEFAULT 'local', -- the book folder (v8)
  novel_folder TEXT NOT NULL,
  file_name    TEXT NOT NULL,
  size         INTEGER NOT NULL,           -- -1 when the folder didn't say
  modified_ms  INTEGER,                    -- null when the folder didn't say
  sha256       TEXT NOT NULL,
  book         TEXT NOT NULL,              -- JSON: spine, chapters, series position, cover
  missing      INTEGER NOT NULL DEFAULT 0, -- the file is gone; the row and its chapters stay
  PRIMARY KEY (folder_id, novel_folder, file_name)
);

-- Chapter images kept for offline reading (v6): the files live in images/ in the
-- app's data folder, named by key (a hash of the image's address or place in a book).
CREATE TABLE saved_image (key TEXT PRIMARY KEY, size_bytes INTEGER NOT NULL);
CREATE TABLE chapter_image (
  novel_id    TEXT NOT NULL REFERENCES novel(id) ON DELETE CASCADE,
  chapter_path TEXT NOT NULL,
  image_key   TEXT NOT NULL,
  PRIMARY KEY (novel_id, chapter_path, image_key)
);  -- an image with no row here is deleted by the image store's sweep

-- Downloaded chapter content lives in files (gzip-compressed HTML); this indexes them.
-- Chapters you open are saved through the same mechanism (setting "Save chapters
-- as you read", on by default), so they're available offline and for later analysis.
CREATE TABLE download (
  novel_id      TEXT NOT NULL REFERENCES novel(id) ON DELETE CASCADE,
  chapter_path  TEXT NOT NULL,
  file_path     TEXT NOT NULL,             -- relative to the app's downloads directory
  size_bytes    INTEGER NOT NULL,          -- compressed size on disk
  origin        TEXT NOT NULL,             -- 'manual' (you downloaded it) or 'read' (saved when opened)
  downloaded_at INTEGER NOT NULL,
  PRIMARY KEY (novel_id, chapter_path)
);

-- Plugins' @libs/storage items (LNReader's item JSON: {created, value, expires?}).
CREATE TABLE plugin_storage (
  plugin_id     TEXT NOT NULL,
  key           TEXT NOT NULL,
  item          TEXT NOT NULL,
  PRIMARY KEY (plugin_id, key)
);

-- localStorage/sessionStorage captured by the WebView, for webStorageUtilized plugins.
CREATE TABLE plugin_web_storage (
  plugin_id       TEXT PRIMARY KEY,
  local_storage   TEXT,                    -- JSON object
  session_storage TEXT,                    -- JSON object
  captured_at     INTEGER NOT NULL
);

-- Session mirroring: auth headers captured from a site's own requests in the WebView.
CREATE TABLE site_session (
  plugin_id     TEXT NOT NULL,
  host          TEXT NOT NULL,             -- e.g. api2.wuxiaworld.com (must be under the plugin's site domain)
  header        TEXT NOT NULL,             -- e.g. authorization
  value         TEXT NOT NULL,
  captured_at   INTEGER NOT NULL,
  expires_at    INTEGER,                   -- from the JWT, when it is one
  PRIMARY KEY (plugin_id, host, header)
);
```

Chapters found by library updates, for the Updates tab (schema v2, migration 1 → 2 creates the table and its index). Local: it records what this device saw, so it isn't synced. Entries older than 60 days are removed by the startup cleanup.

```sql
CREATE TABLE update_log (
  id           INTEGER PRIMARY KEY,
  novel_id     TEXT NOT NULL REFERENCES novel(id) ON DELETE CASCADE,
  chapter_path TEXT NOT NULL,
  found_at     INTEGER NOT NULL,
  UNIQUE (novel_id, chapter_path)
);
CREATE INDEX update_log_found ON update_log (found_at);
```

When each novel's chapter list was last fetched from its source (schema v3; migration 2 → 3 creates the table). Local: a fact about this device's cache, so not on the synced `novel` table. It drives the refresh on open.

```sql
CREATE TABLE chapter_list_fetch (
  novel_id   TEXT PRIMARY KEY REFERENCES novel(id) ON DELETE CASCADE,
  fetched_at INTEGER NOT NULL
);
```

## Notes

- **Sync scope (Nov 30 2026)** moves `book_folder` and `book_folder_volume` from device-local to synced (they'll need `updated_at`/`deleted_at`); a schema change for when sync is built. See [what syncs](sync.md#what-syncs-user-nov-30-2026).
- **Cookies** aren't stored here. The WebView already persists them; the HTTP client reads them from the WebView's cookie store.
- **Credentials** (`site_session`, `plugin_web_storage`) are kept in the app's private data, like the WebView's own cookie database, and are never synced or included in exports. Moving them to the OS keychain/keystore is an option if we want them encrypted at rest.
- **Counts** (unread, downloaded, total chapters) come from indexed queries, not stored counters.
- **Removing a novel from the library** sets `in_library = 0`: its reading state stays, as in LNReader. Deleting it entirely is an explicit action (tombstone, then cleanup).
- **Per-novel settings are rows, not a JSON column on `novel`.** A JSON column would put settings in the same synced row as `in_library` and the cached metadata. Last-write-wins on that row could then drop a sort change made on one device when another device refreshes the novel. Rows also avoid parsing and give each setting its own conflict resolution, and new settings still need no schema change.
- **Background cleanup** runs about a minute after app start, off the UI isolate, in small batches:
  - Delete novels that were never added to the library and have no reading state (browse-only cache), once untouched for 30 days.
  - Drop the cached chapter list of non-library novels not opened for 30 days. It's re-fetched if they're opened again.
  - Delete chapters saved as you read (`origin = 'read'`) of novels not in the library, saved more than 30 days ago, when the novel hasn't been read for 30 days either (done first, so a novel left with nothing saved can then be removed by the first rule). Library novels and manual downloads are never removed. Reading state (History) is kept; the text is fetched again if opened.
  - Remove download files with no `download` row, and vice versa.
  - There is no storage limit for saved-as-read chapters (removed Nov 11 2026: novels are small, a 7,000-chapter novel is under 10 MB; "Save chapters as you read" can be turned off, and Settings > Storage deletes them). Stray files are only removed when older than 10 minutes, so a save in progress is safe; startup cleanup is in `app/lib/core/storage_manager.dart`.
  - Tombstones are kept for now; they get purged once sync exists and the server has confirmed them.
