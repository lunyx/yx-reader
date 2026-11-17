# WebView evaluation

> **Status: chosen (user, Nov 9 2026); every check passed on Android.** Desktop platforms are verified when the user first runs a desktop build. Researched Nov 9 2026 from pub.dev, package sources and docs. **Not yet run on devices:** this cloud container has no display or desktop GUI libraries. Validation is a small test app the user runs on Android, Windows, macOS and Linux (see the end).

**Recommendation: [`webview_all`](https://pub.dev/packages/webview_all)**, behind our own small interface (as with the JS engine), with [`flutter_inappwebview`](https://pub.dev/packages/flutter_inappwebview) as the fallback.

## What we need

From the [in-app WebView](../architecture/webview.md) design, [session mirroring](../priority-plugins.md#proposal-session-mirroring) and the plugin host:

1. **Platforms:** Android, Windows, macOS, Linux (iOS nice to have). Embedded in the app window, not a separate popup window.
2. **Read cookies**, including HttpOnly ones such as Cloudflare's `cf_clearance`, so our HTTP client can send them.
3. **Inject a script before page scripts run, and receive messages from it.** Needed to capture the auth headers a site sends (session mirroring) and to read `localStorage`/`sessionStorage`.
4. **Set the user agent** to match our HTTP client. Cloudflare clearance is tied to the UA.
5. **Hidden ("offscreen") sessions:** load a site without showing it, so it can renew a login by itself.
6. Maintained.

## Candidates

| Package | Platforms | Latest | Notes |
|---|---|---|---|
| **webview_all** | Android, iOS, macOS, Windows (WebView2), **Linux (WebKitGTK 4.1)**, web | 1.4.12, Nov 2026 (releases weekly) | Same API as the official `webview_flutter`, plus `getCookies`, user scripts at document start, JS channels, `setUserAgent`, **offscreen sessions** and website-data cleanup. 154 GitHub stars, small team; ~21k downloads/month. Used by PiliPlus (20k+ stars). |
| **flutter_inappwebview** | Android, iOS, macOS, Windows, web; **Linux only in a beta** (WPE WebKit) | 6.1.5 stable (Oct 2024); 6.2.0-beta.3 (Feb 2026) | Most capable and most used (3.8k stars, 1.3M downloads/month; used by Mangayomi and Kazumi): full cookie manager, request interception, headless WebView, user scripts, JS handlers. But no stable release in two years, repo quiet since Feb 2026, 228 open issues. Its Linux backend needs WPE WebKit, which few distros install by default. |
| webview_flutter (official) | Android, iOS, macOS only | 4.14.1, Jul 2026 | No Windows or Linux. Can't read cookies. |
| desktop_webview_window | Windows, macOS, Linux | 0.4.2, Nov 2026 | Opens a **separate window**, desktop only. Apps pair it with another package for mobile. |
| webview_windows | Windows only | 0.4.0, Feb 2024 | Stale. |
| webview_cef | Windows, macOS, Linux (Chromium Embedded) | 0.6.2 | Bundles Chromium (~100+ MB); desktop only. |

Similar apps typically combine several packages per platform (for example Kazumi uses flutter_inappwebview, webview_windows and desktop_webview_window). We'd rather have one package and one code path.

## Why webview_all

- The only actively maintained option that covers **all our platforms with one embedded widget**, using each OS's system web view (WebView2 on Windows, WebKitGTK on Linux, WKWebView on Apple, Android WebView). Nothing to bundle.
- Has every capability on our list, including the two that matter most for logins and Cloudflare: **reading cookies** and **offscreen sessions**.
- Its API is the official `webview_flutter` API, so if it stalls, the mobile side falls back to the official package with little change.

## Risks

- **Small team** (same shape as jsf). Mitigation: our own interface (`SiteBrowser`: show a site, read cookies, inject the capture script, run an offscreen session, set the UA), with only one adapter file importing the package. flutter_inappwebview is the fallback adapter.
- **Platform differences in cookie access**, for example whether HttpOnly cookies are returned and with which attributes. Each OS web view differs here. This is the first thing the device test checks.
- **Cloudflare may still reject our HTTP client** even with a valid `cf_clearance`. Newer Cloudflare checks also look at the TLS fingerprint, which differs between Dart's HTTP client and a browser. That's a question for the HTTP-client choice (next step), not for the WebView. Options: use the platform's native HTTP stack where available (Chrome's network stack on Android via `cronet_http`, `NSURLSession` on Apple via `cupertino_http`), or load protected pages through the WebView itself.

## Device results

**Android** (Samsung Galaxy Z Fold, Nov 9 2026), webview_all 1.4.12:

| Check | Result |
|---|---|
| Read cookies (wuxiaworld.com) | ✅ 5 cookies |
| Capture the `Authorization` header the site's own code sends | ✅ captured on every logged-in request to `api2.wuxiaworld.com` |
| Use the captured token from Dart (OIDC `userinfo`) | ✅ 200, so **session mirroring works** |
| Offscreen session after an app restart picks up the login | ✅ fresh token captured in ~1 s. The access token is valid for 30 days, so renewal is rarely needed. |
| Cloudflare clearance reused by Dart's HTTP client | ✅ freewebnovel.com: after passing the challenge in the WebView, `cf_clearance` was readable, and Dart's `HttpClient` with the same UA and cookies got the page (200) instead of a challenge |

Lesson: Wuxia World's login must be started from the site's own Login button. Opening its identity login page directly signs you in there but never hands the token back to the site, because the OpenID Connect flow is started by the site.

## Validation before committing

A small test app (`spikes/webview/`, removed from the repository on Nov 17 2026; the last commit that has it is `ee897d0`) the user ran on each platform. It checks:

1. Open Wuxia World, log in. We read its cookies and capture the `Authorization` header the site sends (session mirroring).
2. Read `localStorage`.
3. Open a Cloudflare-protected source (nowsecure.nl no longer challenges; freewebnovel.com does), pass the challenge, read `cf_clearance`, and make a request with it from Dart's HTTP client. Does Cloudflare accept it?
4. Close the app, reopen it, renew the Wuxia World login in an offscreen session.

If step 3 fails on a platform, that informs the HTTP-client decision rather than the WebView choice.
