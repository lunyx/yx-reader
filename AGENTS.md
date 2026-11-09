# AGENTS.md

Guidance for AI coding agents working on this repository. This file is an index; the documentation lives in [`docs/`](docs/). Read the pages relevant to your task before starting.

A ground-up Flutter rewrite of LNReader that stays compatible with existing LNReader plugins.

## Contents

- [Project overview](docs/overview.md): goals, motivation, target platforms, LNReader reference source
- Architecture
  - [Plugin host](docs/architecture/plugin-host.md): QuickJS runtime, host APIs, plugin contract, compatibility suite (highest risk; build first)
  - [Local data](docs/architecture/local-data.md): drift/SQLite, write batching, concurrency, data model
  - [Accounts and sync](docs/architecture/sync.md): backend, sync scope, conflict rules
  - [Reader](docs/architecture/reader.md): WebView-based reader
  - [In-app WebView](docs/architecture/webview.md): Cloudflare, cookies, web storage capture
- [Roadmap](docs/roadmap.md): feature inventory by phase (MVP, phase 2, phase 3, deferred)
- [Open decisions](docs/open-decisions.md): questions to confirm with the user before committing
- [Working conventions](docs/conventions.md): development and testing rules
