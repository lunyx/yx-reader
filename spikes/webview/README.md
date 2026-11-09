# WebView device test

Small app that checks whether [`webview_all`](https://pub.dev/packages/webview_all) can do what yx-reader needs (see [docs/evaluations/webview.md](../../docs/evaluations/webview.md)). Secrets are never shown in full.

## Run

Android: install the APK from the session, or build it yourself:

```sh
flutter build apk --release --split-per-abi   # → build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
# or, with a device connected:
flutter run --release
```

Desktop (later): `flutter run -d windows` / `-d macos` / `-d linux`. On Linux, install WebKitGTK 4.1 first (Debian/Ubuntu: `sudo apt install libwebkit2gtk-4.1-dev`).

## Test steps

1. **Wuxia World login (Browser tab).** Tap *Wuxia World*, then use **the site's own Login button** and sign in. Don't open the login page directly: the site's OpenID Connect flow only completes when the site itself starts it. Then open a novel or two, so the site makes some logged-in requests. Lines like `Captured authorization for api2.wuxiaworld.com` should appear in the log (Tests tab).
2. **Tests tab:** tap **▶ Run all checks** for a ✅/❌ summary, or the individual checks:
   - **1. Read cookies**: shows which cookies the app can read for the current page.
   - **2. Read localStorage**: should list the Wuxia OIDC user (token present, expiry time).
   - **4. Use captured Wuxia token**: calls Wuxia's user-info endpoint from Dart with the captured header. `OK … userinfo 200` means session mirroring works.
3. **Cloudflare.** Browser tab → *Cloudflare test* (nowsecure.nl). Wait until the page loads past the check. Then in the Tests tab tap **1. Read cookies** (look for `cf_clearance PRESENT`) and **3. Dart HTTP with cookies** (`OK, page served` vs `CLOUDFLARE CHALLENGE`). Optionally repeat on a Cloudflare-protected novel site you use.
4. **Restart and renew.** Fully close the app, reopen it, go to the Tests tab and tap **5. Offscreen renew**. It loads Wuxia World invisibly and should capture a fresh token.
5. Tap **Copy report** and paste it back.
