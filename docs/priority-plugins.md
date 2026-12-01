# Priority plugins

The plugins the user reads with day to day. Get these working first and put them at the top of the compatibility suite. Sources checked against `lnreader-plugins` at commit `a38db6d` (Nov 7 2026).

Must work:

| Plugin (as installed) | Version | Source in `lnreader-plugins` | What it needs from the host |
|---|---|---|---|
| **AllNovelFull** (most used) | 2.2.2 | `plugins/multisrc/readnovelfull/template.ts`, id `anf.net`, site `https://novgo.net/` | `fetchApi`, `cheerio`, `htmlparser2` (`Parser`), `@libs/novelStatus`, `@libs/filterInputs`, filters |
| **Wuxia World** | 0.5.1 | `plugins/english/wuxiaworld.ts` | `fetchApi`, `fetchProto` (protobufjs, gRPC-web), `cheerio`, **a logged-in session** (see below) |

Also installed but not a priority (may be outdated): **Novel Bin** 2.2.2 (`plugins/english/novelbin.ts`) and **LightNovelPub** 2.2.0 (likely `plugins/multisrc/webnovelworld`, whose sources are marked `down`). They're still useful as extra compatibility cases.

AllNovelFull is a plain HTML scraper. Wuxia World is the hard one.

## Wuxia World: why login doesn't work in LNReader

Symptom: you log in through LNReader's WebView, but locked chapters still don't load.

Cause: **Wuxia World doesn't use cookies for its API.** It checked out like this in the site's own JS (`www.wuxiaworld.com`, Nov 2026):

- Login is OpenID Connect through `https://identity.wuxiaworld.com`, client id `wuxiaworld_spa`, scopes `openid profile api email offline_access`, using `oidc-client-ts`.
- The signed-in user (access token and refresh token) is stored in the site's **`localStorage`**, not in cookies.
- Every chapter request to `api2.wuxiaworld.com` (gRPC-web) sends `Authorization: Bearer <access_token>`.

The LNReader plugin sends no `Authorization` header and doesn't set `webStorageUtilized`, so it never reads the token from `localStorage`. Sharing cookies between the WebView and the HTTP client can't fix this.

Possible fixes:

- **Targeted:** patch the plugin to read the token and send the header. This needs an upstream change or a forked plugin, and only fixes this one site.
- **Broad, host-side (proposed):** session mirroring, described [below](#proposal-session-mirroring). Needs no plugin change and should work for any site that logs in through the browser.

## Implications for the plugin host

- Login state for a site can live in cookies, `localStorage`, `sessionStorage`, or a token header. The host should persist all of them per plugin and share cookies with the WebView. Don't assume cookies are enough.
- Show the user clearly whether they're logged in to a source and when the session expired, rather than failing silently on locked chapters.

## Proposal: session mirroring

Make plugin requests carry the same credentials the site's own page would send, whatever form those take. Plugins don't change.

1. **Cookies.** The HTTP client and the in-app WebView share one cookie jar.
2. **Auth headers.** While the user is on a site in the in-app WebView, an injected script wraps `fetch` and `XMLHttpRequest` and reports the auth headers the site's own code sends (`Authorization`, CSRF/XSRF token headers), along with the host each was sent to. The host stores them per plugin.
3. **Replay.** When a plugin request goes to a host with a recorded header, and the plugin didn't set that header itself, the host's fetch layer adds it. This happens in Dart, below the JS layer, so plugin code never sees the token.
4. **Scope.** Only replay to hosts under the plugin's own site domain (`api2.wuxiaworld.com` is under `wuxiaworld.com`). Never send credentials to any other domain.
5. **Renewal.** If the token is a JWT, read its expiry. When it has run out (or is about to), load the site in a hidden WebView so its own code renews the session (Wuxia World's does this silently using its refresh token), then capture the new header. If that fails, the source is logged out. A site renews its own token only when it is about to run out, so renewing earlier would only load the site for nothing.
6. **UI.** Show per source: logged in as X / session expired / not logged in, with a button to log in through the WebView.

### Status (Nov 20 2026)

- **Capture and replay:** cookies shared with the WebView; capture of auth headers (`captureScript`, `recordCapture`); storage per plugin (`SessionStore`) and replay to the exact host it came from, never over a header the plugin set, never after expiry.
- **Renewal** (`SessionRenewer`): when a source's saved token has run out (or runs out within 10 minutes), its site is loaded in a hidden browser and the site renews itself; the new token is captured and saved.
  - *Library updates* renew before a source's novels are checked (up to 30 s). *Reading* does too: opening a chapter, or refreshing a novel by hand, renews first (up to 12 s, "Renewing your login…" in the reader); if it worked and the chapter was marked locked, the novel's chapter list is refreshed first so the chapter opens in full.
  - After a failed try it does not load the site again for 10 minutes, so opening chapter after chapter doesn't make each wait. Logging in again ends the wait.
- **Telling you** (user, Nov 20 2026), by who started the work, as for other results:
  - A library update that can't renew a login sends **one notification per source per expiry** ("Wuxia World: login expired. Locked chapters can't be opened. Tap to log in."), which opens the site in the in-app browser. Never a snackbar over the reader.
  - A novel with locked chapters whose source's login has expired shows **one banner above its chapters** (not one per chapter) with a Log in button; chapters keep their lock icon, and a locked chapter's long-press menu says to log in again.
  - The reader shows **"Preview only: your login has expired" with a Log in button under a locked chapter's title**. When you log in again with the preview on screen, the novel is refreshed and the preview becomes the chapter.
  - Browse > Sources shows **"Logged in, until <date>" or "Login expired" with a Log in button** under each source that has a saved login, and nothing for one without.
- The login state comes from the saved tokens' expiry (`SessionStore.statusOf`): none, good until a date, or run out. A token without a readable expiry counts as good and is never renewed.

Why this is broad rather than a Wuxia World hack: it captures whatever the site actually does, whether cookies, a bearer token or a CSRF header, without knowing which login library the site uses.

Limits:
- The site's code has to make at least one authenticated request while the WebView is open (Wuxia World's home page does, to fetch the current user).
- It won't work for sites that bind tokens to the browser (DPoP, request signing). That's rare for reading sites.
- Desktop and Android WebView packages must support script injection and messages from JS to Dart. Add this to the WebView package criteria.
