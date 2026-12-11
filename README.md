# yx reader

A light novel reader primarily for Android, written in Flutter. Other platforms may come later.

## Motivation

[LNReader](https://github.com/LNReader/lnreader) had various bugs that annoyed me, and lacked certain features that I wanted. I didn't want to maintain my own plugin repo, so it's compatible with [LNReader plugins](https://github.com/LNReader/lnreader-plugins).

## Features

- Automatic checks for new chapters
- Offline reading
- Infinite scrolling across chapters
- Footnote popups
- TTS with Android Auto support
- EPUB folders, on the device or a WebDAV server, read as novels (one subfolder per novel, one EPUB per volume)
- Global search can also look in sources you haven't installed, with a preview before installing
- Logins for sources are mirrored from the in-app browser and renewed automatically when they expire
- Cloudflare checks can go through an optional Byparr server

## Install

With [Obtainium](https://github.com/ImranR98/Obtainium), which installs the app and keeps it updated:

1. In Obtainium, tap **Add App**.
2. Paste `https://github.com/lunyx/yx-reader` as the app source URL and tap **Add**.
3. Tap **Install**.

Obtainium checks for new releases in the background and notifies you when one is out. You can also download the APK yourself from [Releases](https://github.com/lunyx/yx-reader/releases).

Requires Android 7.0 or later on a 64-bit (arm64) phone.

## License

[MIT](LICENSE). Third-party code and licenses: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
