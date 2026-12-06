# Releasing

A release is a GitHub release with the APK attached. Obtainium on the phones follows the repository's releases and offers the update.

## Making one

Type `/release` in Claude Code (optionally with a version: `/release 0.2.0`; default the next patch version). The skill (`.claude/skills/release/SKILL.md`):

1. checks that `main` is clean and pushed,
2. bumps the version in `app/pubspec.yaml` and `app/lib/core/app_info.dart` (the build number always goes up by one; a test fails when the two differ),
3. drafts release notes from the commits since the last release, for you to review and edit,
4. after you approve: commits `Release <version>`, creates the annotated tag `v<version>` with the notes as its message, and pushes both,
5. follows the release workflow and links the release.

By hand it's the same: bump the version in both files and commit, then `git tag -a v0.1.37 --cleanup=verbatim -F notes.md` (first line the title, then a blank line and the notes) and `git push --atomic origin main v0.1.37`.

## What the workflow does

`.github/workflows/release.yml`, on every pushed `v*` tag:

- **CI first, without repeating it:** it looks up the CI run for the tagged commit (waiting if it's still going) and stops if it failed. If there is none (CI skips changes that only touch docs or Markdown), it runs `ci.yml` itself. The checks are defined only in `ci.yml`; Flutter's version and setup only in `.github/actions/setup-flutter`.
- **Version:** the tag must match `app/pubspec.yaml`.
- **Build:** `tool/signed.dart` with the **GH CI** 1Password service account (secret `OP_SERVICE_ACCOUNT_TOKEN`), the same command as a local build. See [signing](phone-testing.md#signing).
- **Checks the APK:** the native libraries are in it, and it's signed with the app's key alone (`CERT_SHA256` in the workflow). Change that value only together with a key rotation.
- **Publishes** `yx-reader-<version>-arm64.apk`; the tag message's first line is the title, the rest the notes. GitHub allows notes up to 125,000 characters; a tag message has no practical limit.

About 5–10 minutes on a Linux runner. Obtainium only sees releases of a public repository.

## If it fails

Fix the cause on `main`, then release the next patch version. Don't move or reuse a tag that was pushed: a phone may already have seen it.
