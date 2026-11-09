# Working conventions

- Start with a plugin-host spike as a standalone package with its own tests before building UI.
- Keep the plugin host behind a Dart interface (`PluginRuntime`) so the engine can be swapped.
- All DB access goes through drift DAOs; no raw SQL in UI code.
- Write integration tests for the plugin compatibility suite and unit tests for sync conflict resolution.
- Respect site rate limits; never hammer sources in tests (cache fixtures where possible).
