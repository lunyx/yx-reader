---
name: release
description: Cut a yx reader release - bump the version, draft release notes for the user to review, then commit and push the bump to main (or open a pull request); the Release workflow tags, builds and publishes the APK.
argument-hint: "[version, e.g. 0.1.37; default: next patch]"
disable-model-invocation: true
---

# Release yx reader

A release starts when a commit with a new version reaches `main`: `.github/workflows/release.yml` checks that `app/pubspec.yaml` and `app/lib/core/app_info.dart` agree and that the notes file `release-notes/<major>/<version>.md` exists, waits for (or runs) CI on that commit, builds the APK signed with the app's key from 1Password, creates the tag `v<version>` and publishes a GitHub release with the notes. Obtainium on the phones picks it up from there. Nobody pushes a tag. Background: `docs/guides/releasing.md`.

Arguments: `$ARGUMENTS` (the version; empty means the next patch version).

## 1. Check the starting point

- Nothing uncommitted (`git status --short` empty), and after `git fetch origin main --tags` the current branch contains `origin/main` (`git merge-base --is-ancestor origin/main HEAD`). If any of these fails, stop and tell the user; don't stash, pull or push on your own.
- The last release: `git describe --tags --abbrev=0 --match 'v*'`.

## 2. Choose the version

- Current: the `version:` line of `app/pubspec.yaml`, `name+build` (e.g. `0.1.36+37`).
- New name: the argument if given, else the patch number plus one. The build number always goes up by one.
- The new version must be higher than the last release's, and the tag `v<name>` must not exist yet (`git tag -l`, `git ls-remote --tags origin`).

## 3. Draft the release notes, and wait for the user

Read everything since the last release: `git log <last tag>..HEAD` with full messages, and the diffs where a message doesn't make the change clear.

Write the notes for someone using the app, not for a developer:

- Group under `### New`, `### Improved` and `### Fixed`, leaving out empty groups.
- One short bullet per change a user would notice, in plain words: what they can do now, or what works better. Merge commits that are one change. Name screens and settings as the app shows them.
- Leave out what a user can't see: CI, tests, docs, refactors, tooling, the signing setup. If nothing user-visible changed, say so in one line.
- Call the speech feature "TTS".
- No title line (the release is always titled `yx reader <name>`), no commit hashes or PR numbers.

Show the user the version (old → new) and the notes, and **stop until they approve** or ask for changes. Approval is for this release only. Say that pushing to `main` (or merging the pull request) publishes the release.

## 4. Commit and push

After the user approves:

1. Set the new version (`name+build`) in both places that hold it: the `version:` line of `app/pubspec.yaml`, and `appVersion` in `app/lib/core/app_info.dart`.
2. Write the approved notes exactly to `release-notes/<major>/<name>.md` (e.g. `release-notes/1/1.0.3.md`). Check with `tool/release_version.sh`: it must print `release=true`.
3. Commit only those three files: `Release <name>`, with the usual attribution trailer.
4. Push to `main`: `git push origin HEAD:main`. Where pushing to `main` isn't allowed (a cloud session), push the session's branch and open a pull request into `main` instead, with the notes in its description, and tell the user that merging it releases.

## 5. Follow the release

- Once the commit is on `main`, find the run: `gh run list --workflow release.yml --limit 1`, then `gh run watch <id> --exit-status`.
- Success: give the user the release's link (`gh release view v<name> --json url --jq .url`).
- Failure: show the failing step's log (`gh run view <id> --log-failed`) and stop. Don't delete or move tags, or push anything else, without asking: a tag the phones may have seen must not change silently.
