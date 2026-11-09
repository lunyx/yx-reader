# Accounts and sync

> **Status: proposal.** Nothing on this page has been decided. Confirm with the user before building on it; see [open decisions](../open-decisions.md).

- **Leading candidate: Supabase** (Postgres + auth + generated API + row-level security, good Flutter SDK). The alternative is Auth0; it would require building and hosting a separate API. Not decided.
- The app **never connects to Postgres directly** and never ships DB credentials.
- Proposed sync scope: library, categories, novel-category links, chapter read state / bookmarks / progress, history, repositories, installed plugin list, selected settings. **Chapter content is not synced** (large, re-downloadable).
- Proposed conflict rules: per-record `updated_at`, last write wins; for reading progress, take the furthest position. Sync runs in the background in batches after local writes.
- Synced tables need stable UUIDs and tombstones; see [local data](local-data.md).
- Keep local export/import (JSON + optional downloaded files, zip) as a safety net. Optionally support importing LNReader backups.
