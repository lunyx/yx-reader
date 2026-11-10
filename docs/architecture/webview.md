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
- No limit of our own on concurrent solves (user, Nov 10 2026: the sites are all different, and the server has its own limits). If the server is unreachable (not on the VPN), the connection attempt gives up after 1.5 s (about four times the ~330 ms round trip measured over the VPN, with room for one lost packet; a refused connection fails at once) and it isn't asked again for 60 seconds, so blocked requests don't each wait for a timeout.
- Debug log: every request lists the **names** of the cookies sent (never values), and a challenge is logged with its `cf-mitigated` and `server` headers, so a failure shows whether a clearance cookie was sent and still refused.
- **Host memory** (user, Nov 10 2026): a host the solver answered for goes straight to the solver for 15 minutes (GET only), skipping the direct request that would be blocked again. If the solver then doesn't answer, the host is forgotten and asked directly. Image, font, audio, video, PDF and zip URLs (by extension) never take the shortcut, and a solver reply with such a content type counts as no answer: Byparr returns text, so it can't carry files. Covers on a host that challenges images therefore show the placeholder (the web view cookies may still help); most sites challenge pages, not images.
- **Quiet while unreachable** (user, Nov 10 2026; setting "Don't prompt while it's unreachable", on by default, shown when a solver is set): when the solver is set but couldn't be reached (VPN off, away from home), an unanswered challenge doesn't show the web view prompt; the request fails as it would without a prompt, and the solver is used again once it can be reached. A reachable solver that fails to solve still prompts. So that the failure makes sense, the error shown for that source (failed search rows, browse, novel, preview and reader error screens) gets an extra line, "Blocked by a Cloudflare check, and the solver isn't reachable.", for five minutes after it happened (`BlockedNotes`). No snackbar (user, Nov 10 2026). The log line reads "Cloudflare challenge: solver unreachable, web view prompt skipped". "Unreachable" means any failure to talk to the server: no route, refused, a connection dropped mid-solve (the network changed; found in a real log on Nov 10 2026, where an aborted solve was mistaken for a solver failure and still prompted) or a timeout. A solver that answers but can't solve (e.g. a challenge it times out on) is not unreachable and still prompts.
- Not built: running the request inside a hidden WebView (a real browser on the same IP, so it works away from home and for any method), and Byparr sessions to speed up repeated solves on one host.
