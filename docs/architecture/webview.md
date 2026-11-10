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

## Cloudflare solver (Byparr)

Cloudflare ties a clearance cookie to the IP, the user agent and, on stricter sites, the browser's TLS/HTTP2 fingerprint. Plugin requests use Dart's HTTP client, so a cookie earned in the web view isn't always accepted for them. An optional **Cloudflare solver** (Settings > Network, user request Nov 10 2026) covers that: the address of a Byparr (FlareSolverr-compatible) server, with a Test button that calls its `/health`.

- When a **GET** is blocked by a Cloudflare check and a solver is set, the page is fetched through `POST <server>/v1 {cmd: request.get, url, maxTimeout}` and its page content is the plugin's response. The solver's cookies are **not** used: they are tied to the server's IP and browser. If it answers, no challenge snackbar is shown; if it can't, the plugin gets the original response and the snackbar and web view work as before.
- Verified against a real Byparr 3.0.4 (Nov 10 2026): GET works; **POST is not sent as POST** (`request.post` came back as a GET) and **custom headers are ignored**, so only GET goes through it. Its browser asks for `Accept: text/html`.
- A browser shows a JSON or plain-text reply inside a viewer page (`<html>…<pre>…</pre>`); the text is unwrapped using the reply's content type before it reaches the plugin.
- At most 3 solves run at once (each runs a browser on the server). If the server is unreachable (not on the VPN), the connection attempt gives up after 1.5 s (about four times the ~330 ms round trip measured over the VPN, with room for one lost packet; a refused connection fails at once) and it isn't asked again for 60 seconds, so blocked requests don't each wait for a timeout.
- Debug log: every request lists the **names** of the cookies sent (never values), and a challenge is logged with its `cf-mitigated` and `server` headers, so a failure shows whether a clearance cookie was sent and still refused.
- Not built: running the request inside a hidden WebView (a real browser on the same IP, so it works away from home and for any method), and Byparr sessions to speed up repeated solves on one host.
