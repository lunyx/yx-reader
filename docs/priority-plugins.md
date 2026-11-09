# Priority plugins

The plugins the user reads with day to day. Get these working first and put them at the top of the compatibility suite. Sources checked against `lnreader-plugins` at commit `a38db6d` (Nov 7 2026).

| Plugin (as installed) | Version | Source in `lnreader-plugins` | What it needs from the host |
|---|---|---|---|
| **AllNovelFull** (most used) | 2.2.2 | `plugins/multisrc/readnovelfull/template.ts`, id `anf.net`, site `https://novgo.net/` | `fetchApi`, `cheerio`, `htmlparser2` (`Parser`), `@libs/novelStatus`, `@libs/filterInputs`, filters |
| **Novel Bin** | 2.2.2 | `plugins/english/novelbin.ts` | `fetchApi`, `cheerio`, `@libs/defaultCover`, `@libs/novelStatus`, filters |
| **LightNovelPub** | 2.2.0 | Probably `plugins/multisrc/webnovelworld/template.ts` (the `LightNovelPub Vip` entry), but that source is marked `down` there, and no plugin is named exactly "LightNovelPub". Confirm which repository it was installed from. | `fetchApi`, `cheerio`, `dayjs`, filters |
| **Wuxia World** | 0.5.1 | `plugins/english/wuxiaworld.ts` | `fetchApi`, `fetchProto` (protobufjs, gRPC-web), `cheerio`, **a logged-in session** (see below) |

The first three are plain HTML scrapers. Wuxia World is the hard one.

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
5. **Renewal.** If the token is a JWT, read its expiry. Before it expires, or after a 401/403, load the site in a hidden WebView so its own code renews the session (Wuxia World's does this silently using its refresh token), then capture the new header. If that fails, mark the source as logged out.
6. **UI.** Show per source: logged in as X / session expired / not logged in, with a button to log in through the WebView.

Why this is broad rather than a Wuxia World hack: it captures whatever the site actually does, whether cookies, a bearer token or a CSRF header, without knowing which login library the site uses.

Limits:
- The site's code has to make at least one authenticated request while the WebView is open (Wuxia World's home page does, to fetch the current user).
- It won't work for sites that bind tokens to the browser (DPoP, request signing). That's rare for reading sites.
- Desktop and Android WebView packages must support script injection and messages from JS to Dart. Add this to the WebView package criteria.
