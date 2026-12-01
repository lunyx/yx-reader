# storage

The app's local database: drift on SQLite, opened on a background isolate in WAL mode. Schema and rationale: [docs/architecture/schema.md](../../docs/architecture/schema.md), [docs/architecture/local-data.md](../../docs/architecture/local-data.md).

Pure Dart (no Flutter), so tests run with `dart test`. SQLite itself is bundled for every platform by `package:sqlite3` build hooks.

```dart
final db = AppDatabase.open(File('$appDataDir/yx.db'));
final id = await db.libraryDao.upsertNovel(NovelInput(pluginId: 'anf.net', path: path, name: name));
await db.libraryDao.replaceChapters(id, chapters);          // one transaction
await db.libraryDao.savePosition(id, chapterPath, anchor);  // reading progress
final resume = await db.libraryDao.continueReading(id);
```

| DAO | Covers |
|---|---|
| `libraryDao` | novels, cached chapter lists, reading state, continue reading, history, library view with counts |
| `categoriesDao` | categories and membership (tombstones for sync) |
| `sourcesDao` | repositories, installed plugins |
| `settingsDao` | app settings and per-novel settings (JSON values) |
| `downloadsDao` | download index (`manual` vs saved-as-read), storage totals, eviction order |
| `pluginDataDao` | plugin `@libs/storage`, captured web storage, site sessions (device-local) |
| `maintenanceDao` | background cleanup |

## Development

```sh
dart run build_runner build                                        # regenerate *.g.dart (committed)
dart run drift_dev schema dump lib/src/database.dart drift_schemas/ # after a schema change: snapshot for migration tests
dart test
```

Schema changes: bump `schemaVersion`, add a migration step in `AppDatabase.migration`, dump the new schema snapshot, and add a migration test against the previous snapshot.
