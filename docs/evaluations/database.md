# Local database evaluation

> **Status: decided.** The user approved drift on Nov 9 2026.

**Recommendation: [`drift`](https://pub.dev/packages/drift) on SQLite**, as already proposed in [local data](../architecture/local-data.md).

## What we need

- All platforms (Android, Windows, macOS, Linux, ideally iOS), working fully offline.
- Fast bulk writes (a library update inserts thousands of chapters) **off the UI isolate**, which was LNReader's problem.
- Relational data (novels, chapters, categories, history) with migrations as the schema evolves.
- Reactive queries, so the UI updates when data changes.
- Fits the later plans: importing LNReader backups (LNReader uses SQLite), and account sync with a Postgres-backed service (Supabase was the leading candidate). Superseded Dec 11 2026: sync goes through the user's own storage instead (see [sync](../architecture/sync.md)); drift is unaffected.

## Candidates

| Package | What it is | Latest | Notes |
|---|---|---|---|
| **drift** | Typed SQL layer on SQLite | 2.35.4, Nov 2026 | 3.3k stars, ~1.9M downloads/month, very active. All platforms. Background isolate support (`NativeDatabase.createInBackground`), transactions/batches, migrations with schema tests, reactive streams, compile-time-checked queries. |
| sqflite | Raw SQLite plugin | 2.4.5 | Android, iOS, macOS only; desktop needs an extra FFI variant. Raw SQL, no typed layer or migrations tooling. |
| isar / isar_community | Object database | 3.1.0 (2023) / 3.4.1 | Original abandoned by its author; community fork has a small following. Not relational. |
| ObjectBox | Object database | 5.3.2 | Fast, but its database core isn't open source, and its sync is a commercial product. Not relational. |
| Realm | Object database | 20.2.0 | MongoDB deprecated Realm's sync in 2024; future unclear. |
| hive_ce | Key-value store | 2.23.2 | Good for small settings, not for relational library data. |

## Why drift

- **Relational and SQLite-based**, matching LNReader's data model and backups (LNReader is SQLite too), and the Postgres side of a future sync service.
- **Directly addresses LNReader's performance problem:** the database runs on a background isolate, and batched transactions make bulk chapter inserts cheap.
- **Mature and very active**, with the strongest maintenance record of the options.
- **Sync path:** SQLite plus Postgres is the setup sync engines like PowerSync target, and drift works with it. That's an option for the sync decision later, not a commitment now.

## Plugin storage

Plugin `@libs/storage` items and captured web storage live in a small drift table (`plugin_storage`: plugin id, key, item JSON). The plugin host's `HostServices.readStorage` / `writeStorage` map to it, and writes are batched.
