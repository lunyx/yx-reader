# Releasing

A release is a GitHub release with the APK attached. Obtainium on the phones follows the repository's releases and offers the update.

**A new version reaching `main` is the release.** Nobody pushes a tag: the release workflow sees the new version, builds, creates the tag `v<version>` and publishes. So a version bump can go straight to `main` or through a pull request (the way a cloud session has to, since it can't push to `main`); merging it releases.

## Making one

Type `/release` in Claude Code (optionally with a version: `/release 0.2.0`; default the next patch version). The skill (`.claude/skills/release/SKILL.md`):

1. checks that the work to release is committed and on top of `main`,
2. bumps the version in `app/pubspec.yaml` and `app/lib/core/app_info.dart` (the build number always goes up by one),
3. drafts release notes from the commits since the last release, for you to review and edit,
4. after you approve: writes the notes to `release-notes/<major>/<version>.md`, commits `Release <version>` and pushes it to `main`, or opens a pull request when it can't push there,
5. follows the release workflow and links the release.

By hand it's the same: set the version in both files, add the notes file, commit, and push to `main` (or merge the pull request).

## Release notes

One Markdown file per release, in a folder per major version: `release-notes/1/1.0.2.md`. It holds only the notes (`### New`, `### Improved`, `### Fixed`); the release's title is always `yx reader <version>`. The file is committed with the version bump, so the notes can be reviewed in the pull request.

A test (`app/test/app_version_test.dart`) fails when the current version has no notes file or an empty one, so a bump without notes fails CI in its pull request rather than at release.

## What the workflow does

`.github/workflows/release.yml`, on every push to `main` that changes `app/pubspec.yaml`:

- **New version?** `tool/release_version.sh` reads the version from both files and fails if they differ or the notes file is missing or empty. If the tag `v<version>` already exists, the push is something else (a dependency change, say) and nothing is released. Otherwise the version must be higher than every release so far, or it fails.
- **CI first, without repeating it:** it waits for the CI run of the same push and stops if it failed. If there is none, it runs `ci.yml` itself. The checks are defined only in `ci.yml`; Flutter's version and setup only in `.github/actions/setup-flutter`.
- **Build:** `tool/signed.dart` with the **GH CI** 1Password service account (secret `OP_SERVICE_ACCOUNT_TOKEN`), the same command as a local build. See [signing](phone-testing.md#signing).
- **Checks the APK:** the native libraries are in it, and it's signed with the app's key alone (`CERT_SHA256` in the workflow). Change that value only together with a key rotation.
- **Publishes** `yx-reader-<version>-arm64.apk` as the release `yx reader <version>`, with the notes file as its notes, and creates the tag `v<version>` on the commit. GitHub allows notes up to 125,000 characters.

The tag is created by the workflow itself, in the same run: a tag made with the workflow's token doesn't start other workflows, so a separate "release on tag" workflow wouldn't run. Pushing a tag by hand releases nothing.

About 5–10 minutes on a Linux runner. Obtainium only sees releases of a public repository.

## If it fails

Fix the cause on `main`, then release the next patch version. Don't move or reuse a tag that was published: a phone may already have seen it. A run that failed before publishing (CI, build or APK checks) created no tag, so re-running it after a fix that doesn't need new commits (a secret, say) is fine.

Releases up to 1.0.1 were made by pushing tags, with the notes as the tag message; their notes were copied into `release-notes/1/`.
