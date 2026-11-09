# In-app WebView

> **Status: proposal.** Nothing on this page has been decided. Confirm with the user before building on it; see [open decisions](../open-decisions.md).

Needed for:

- opening a source site,
- solving Cloudflare challenges and sharing cookies with the HTTP client used by the [plugin host](plugin-host.md),
- capturing `localStorage`/`sessionStorage` for plugins with `webStorageUtilized`,
- capturing the auth headers a site's own code sends, for [session mirroring](../priority-plugins.md#proposal-session-mirroring).

Package not chosen yet; it needs to support Android and desktop, script injection, and messages from JS to Dart.
