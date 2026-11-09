# Accounts and sync

> **Status: proposal.** Nothing on this page has been decided. Confirm with the user before building on it; see [open decisions](../open-decisions.md).

- **Leading candidate: Supabase** (Postgres + auth + generated API + row-level security, good Flutter SDK). The alternative is Auth0; it would require building and hosting a separate API. Not decided.
- The app **never connects to Postgres directly** and never ships DB credentials.
- Proposed sync scope: library, categories, novel-category links, chapter read state / bookmarks / progress, history, repositories, installed plugin list, selected settings. **Chapter content is not synced** (large, re-downloadable).
- Proposed conflict rules: per-record `updated_at`, last write wins (including reading position); the `read` flag is sticky (read on either side stays read). Sync runs in the background in batches after local writes.
- Synced tables need stable UUIDs and tombstones; see [local data](local-data.md).
- Keep local export/import (JSON + optional downloaded files, zip) as a safety net. Optionally support importing LNReader backups.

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
