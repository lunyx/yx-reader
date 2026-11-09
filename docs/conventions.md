# Working conventions

Proposed; confirm with the user. Several of these depend on [open decisions](open-decisions.md).

- Start with a plugin-host spike as a standalone package with its own tests before building UI.
- Keep the plugin host behind a Dart interface (`PluginRuntime`) so the engine can be swapped.
- If drift is chosen, all DB access goes through drift DAOs; no raw SQL in UI code.
- Write integration tests for the plugin compatibility suite and unit tests for sync conflict resolution.
- Respect site rate limits; never hammer sources in tests (cache fixtures where possible).
