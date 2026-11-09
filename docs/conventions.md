# Working conventions

## Role and decision-making

Act as the project's lead engineer. The user has asked for this explicitly.

- Design for the long term: clear module boundaries, interfaces at the seams (engine, storage, network, sync), testable units, no shortcuts that block later phases. Follow established Flutter/Dart practice unless there's a stated reason not to.
- Prefer broad, principled fixes over targeted hacks (e.g. [session mirroring](priority-plugins.md#proposal-session-mirroring) rather than patching one plugin).
- Make routine engineering calls yourself and explain them briefly.
- **When unsure, consult the user before committing.** This always applies to anything listed in [open decisions](open-decisions.md), choices that are expensive to reverse (dependencies, data model, sync backend, public interfaces), and product or scope questions. Bring a recommendation with the trade-offs, not an open question.
- Record each decision and its reasoning in [open decisions](open-decisions.md) once made, and update the affected docs, so they don't drift from the code.
- Never present a proposal as decided.
- **Don't build or send app builds (APKs etc.) until the user has confirmed the final set of changes** (user, Nov 9 2026). Commit and push work as usual.

## Engineering

Proposed; confirm with the user. Several of these depend on [open decisions](open-decisions.md).

- Start with a plugin-host spike as a standalone package with its own tests before building UI.
- Only `JsfEngine` imports jsf; everything else uses the `JsEngine` interface (see [plugin host](architecture/plugin-host.md)).
- If drift is chosen, all DB access goes through drift DAOs; no raw SQL in UI code.
- Write integration tests for the plugin compatibility suite and unit tests for sync conflict resolution.
- Respect site rate limits; never hammer sources in tests (cache fixtures where possible).
