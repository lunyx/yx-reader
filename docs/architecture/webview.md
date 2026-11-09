# In-app WebView

Needed for:

- opening a source site,
- solving Cloudflare challenges and sharing cookies with the HTTP client used by the [plugin host](plugin-host.md),
- capturing `localStorage`/`sessionStorage` for plugins with `webStorageUtilized`.

Use a WebView package that supports Android and desktop (see [open decisions](../open-decisions.md)).
