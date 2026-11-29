# Testing on a phone

Installing builds on an Android phone over Wi-Fi, reading the app's log, and running it with hot reload. Uses adb's Wireless debugging (Android 11 and later); no cable.

## Once: pair the phone

1. Turn on Developer options: Settings > About phone > tap **Build number** seven times.
2. Developer options > **Wireless debugging**: on. The phone and the computer must be on the same network.
3. Tap **Pair device with pairing code**. The dialog shows an address and a six-digit code. Its port is only for pairing, and differs from the one on the Wireless debugging screen; the code only works while the dialog is open.
4. On the computer: `adb pair <ip>:<pairing port> <code>`

Pairing is remembered on both sides. adb lives in the Android SDK's `platform-tools` (on Windows `%LOCALAPPDATA%\Android\Sdk\platform-tools`).

## Each time

From the repository root, with Wireless debugging on:

| Command | What it does |
|---|---|
| `dart run tool/phone.dart` | Finds the phones on the network and connects adb to each |
| `dart run tool/phone.dart install` | Connects, then installs `app-arm64-v8a-release.apk` over the existing app (data kept) on **every** phone found |
| `dart run tool/phone.dart log` | Connects, then follows the app's log (Flutter's `print`/debug output) on the first phone found |

With several paired phones on the network (an old and a new one), `install` pushes to all of them and reports any that failed; to install on one only, turn Wireless debugging off on the others.

Build the APK first as described in [working conventions](../conventions.md) (arm64 only). For hot reload on the phone: connect, then `flutter run -d <ip:port>` in `app/`.

The phone picks a new port each time Wireless debugging is turned on or the phone restarts, which is why the tool looks it up instead of using a saved address. It asks the network for phones advertising wireless debugging (mDNS) and reads the port from the answer.

## Test builds next to the stable app

A build made with `YX_DEV_BUILD=1` in the environment installs **alongside** the stable app instead of replacing it: application ID `net.lunyx.yxreader.dev`, name "yx reader dev", its own data (add a repository and open a novel there once). Normal builds, CI and other machines are unaffected.

```
YX_DEV_BUILD=1 flutter build apk --release --split-per-abi --target-platform android-arm64
dart run tool/phone.dart install
```

(PowerShell: `$env:YX_DEV_BUILD=1` first.) It is signed with the same key, so the signing rules below apply to it too.

## Signing: why an install can be refused

Android only updates an app with an APK signed by the same key. Otherwise adb says `INSTALL_FAILED_UPDATE_INCOMPATIBLE: ... signatures do not match` and the phone says "App not installed"; the only way past it without the key is uninstalling, which deletes the app's data (library, reading positions, logins).

Release builds are signed with the app's own key when one is configured, and with the machine's debug key otherwise (Gradle prints a warning). Every machine generates its own debug key, so a build without the app's key can't update the installed app. To configure it, put the keystore outside the repository and create `app/android/key.properties` (gitignored):

```properties
storeFile=C:/Users/you/.android/yx-reader-release.keystore
storePassword=...
keyAlias=...
keyPassword=...
```

Or set `YX_SIGNING_STORE_FILE`, `YX_SIGNING_STORE_PASSWORD`, `YX_SIGNING_KEY_ALIAS` and `YX_SIGNING_KEY_PASSWORD` (CI, cloud sessions). Never commit the keystore or its passwords: anyone holding it can sign an update that replaces the app and reads its data. Keep a backup; losing it means the next install needs an uninstall. Check which key an APK has with `apksigner verify --print-certs <apk>` (Android SDK build-tools).

## Troubleshooting

- **`adb mdns services` lists nothing, and `adb devices` doesn't pick the phone up by itself** (seen on Windows, Nov 2026). The phone did advertise and answered a direct query, but adb's own discovery never received a reply, even with the firewall allowing adb on all ports and nothing else on UDP 5353. Two things looked likely and weren't enough on their own: the Hyper-V "Default Switch" adapter having the lowest metric (so multicast left through it rather than the real network), and Apple's Bonjour service holding port 5353 on the LAN address. `tool/phone.dart` avoids all of it: it sends its query out of every LAN interface and asks for a direct reply.
- **"No phone with Wireless debugging on was found" although it's on** (Nov 23 2026): `adb devices` listed the phone at an old port as `offline`. Wireless debugging picks a new port each time it's turned on, and while adb held the dead connection the phone wasn't found. `tool/phone.dart` now disconnects offline wireless entries before searching; by hand, `adb disconnect <ip:port>`.
- **`adb pair` fails with `protocol fault (couldn't read status message)`**: usually the wrong port (the Wireless debugging screen's, not the pairing dialog's) or a code that has expired. Open the pairing dialog again.
- **Gradle fails with `Could not close incremental caches`** (Windows, project and Flutter's pub cache on different drives): Kotlin's incremental compilation can't handle paths on two drive roots. Add `kotlin.incremental=false` to your user-level `~/.gradle/gradle.properties` (not the repository's).
