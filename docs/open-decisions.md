# Open decisions

Nothing below has been decided. Ask the user before committing to any of these, and record the outcome here once decided.

## Technology

- JS engine for plugins: QuickJS (and which binding: `flutter_js`, `flutter_qjs`, other) or something else (see [plugin host](architecture/plugin-host.md)).
  - **Recommendation: `jsf`**, awaiting approval. See the [JS engine evaluation](evaluations/js-engine.md).
- Bundling cheerio/htmlparser2 into the JS runtime vs other HTML-parsing approaches.
- Local database: drift/SQLite or something else (see [local data](architecture/local-data.md)).
- Sync backend: Supabase vs Auth0 + custom API, or something else (see [sync](architecture/sync.md)).
- Sync conflict rules and scope.
- Reader: WebView-based vs native renderer for v1 (see [reader](architecture/reader.md)).
- WebView package for Android + desktop (see [in-app WebView](architecture/webview.md)).
- Logged-in sources: session mirroring (see [priority plugins](priority-plugins.md#proposal-session-mirroring)) vs per-plugin fixes.
- State management (Riverpod suggested) and navigation package.

## Scope

- Feature phasing in the [roadmap](roadmap.md).
- Whether to import LNReader backups.
- iOS distribution channel, if iOS is pursued. The App Store is unlikely because of content rules (Guideline 5.2.2), not the JS engine; see the [JS engine evaluation](evaluations/js-engine.md#ios-app-store-and-the-engine-choice).
