# Accounts and sync

- **Default plan: Supabase** (Postgres + auth + generated API + row-level security, good Flutter SDK). Auth0 was also considered; it would require building and hosting a separate API. Confirm with the user before committing (see [open decisions](../open-decisions.md)).
- The app **never connects to Postgres directly** and never ships DB credentials.
- Sync scope: library, categories, novel-category links, chapter read state / bookmarks / progress, history, repositories, installed plugin list, selected settings. **Chapter content is not synced** (large, re-downloadable).
- Conflict rules: per-record `updated_at`, last write wins; for reading progress, take the furthest position. Sync runs in the background in batches after local writes.
- Synced tables need stable UUIDs and tombstones; see [local data](local-data.md).
- Keep local export/import (JSON + optional downloaded files, zip) as a safety net. Optionally support importing LNReader backups.
