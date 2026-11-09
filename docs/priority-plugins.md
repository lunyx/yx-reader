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

What a fix needs:

1. **Plugin side:** read the stored OIDC user from `localStorage` (key `oidc.user:https://identity.wuxiaworld.com:wuxiaworld_spa`) and add the `Bearer` header to the `fetchProto` calls. This needs `webStorageUtilized = true`, and it's a change to the upstream plugin (or a patched copy we maintain).
2. **Host side:** keep the captured `localStorage` per plugin, and refresh it when the access token expires. `offline_access` means the site issues a refresh token, so the session can be renewed without logging in again. That can happen by reopening the site in a hidden WebView, or by a plugin or host token refresh. Not decided.

## Implications for the plugin host

- Login state for a site can live in cookies, `localStorage`, `sessionStorage`, or a token header. The host should persist all of them per plugin and share cookies with the WebView. Don't assume cookies are enough.
- Show the user clearly whether they're logged in to a source and when the session expired, rather than failing silently on locked chapters.
