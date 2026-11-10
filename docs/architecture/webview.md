# In-app WebView

> **Status: proposal.** Nothing on this page has been decided. Confirm with the user before building on it; see [open decisions](../open-decisions.md).

Needed for:

- opening a source site,
- solving Cloudflare challenges and sharing cookies with the HTTP client used by the [plugin host](plugin-host.md),
- capturing `localStorage`/`sessionStorage` for plugins with `webStorageUtilized`,
- capturing the auth headers a site's own code sends, for [session mirroring](../priority-plugins.md#proposal-session-mirroring).

Package not chosen yet; it needs to support Android and desktop, script injection, and messages from JS to Dart.

## Cookie precedence and failed sources

When the plugin-response cookie jar and the WebView hold a cookie with the same name, the WebView's value wins (`mergeCookies`): it holds what the user just earned (solved Cloudflare check, login), and a stale jar value must not shadow it. Failed rows in global search can be opened in the in-app web view (row tap or the globe button) for any error type, to tell an app problem from a site problem.
