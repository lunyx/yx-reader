---
name: release
description: Cut a yx reader release - bump the version, draft release notes for the user to review, then commit, tag and push; the Release workflow builds and publishes the APK.
argument-hint: "[version, e.g. 0.1.37; default: next patch]"
disable-model-invocation: true
---

# Release yx reader

A release is an annotated tag `v<version>` on a commit of `main` whose `app/pubspec.yaml` has that version. Pushing the tag starts `.github/workflows/release.yml`: it waits for (or runs) CI on that commit, builds the APK signed with the app's key from 1Password, and publishes a GitHub release with the tag's message as its notes. Obtainium on the phones picks it up from there. Background: `docs/guides/releasing.md`.

Arguments: `$ARGUMENTS` (the version; empty means the next patch version).

## 1. Check the starting point

- On `main`, nothing uncommitted (`git status --short` empty), and `git fetch` shows `main` neither ahead of nor behind `origin/main`. If any of these fails, stop and tell the user; don't stash, pull or push on your own.
- The last release: `git describe --tags --abbrev=0 --match 'v*'` (none means this is the first release).

## 2. Choose the version

- Current: the `version:` line of `app/pubspec.yaml`, `name+build` (e.g. `0.1.36+37`).
- New name: the argument if given, else the patch number plus one. The build number always goes up by one.
- The new version must be higher than the last release's, and the tag `v<name>` must not exist yet (`git tag -l`, `git ls-remote --tags origin`).

## 3. Draft the release notes, and wait for the user

Read everything since the last release: `git log <last tag>..HEAD` with full messages (all history for the first release), and the diffs where a message doesn't make the change clear.

Write the notes for someone using the app, not for a developer:

- Group under `### New`, `### Improved` and `### Fixed`, leaving out empty groups.
- One short bullet per change a user would notice, in plain words: what they can do now, or what works better. Merge commits that are one change. Name screens and settings as the app shows them.
- Leave out what a user can't see: CI, tests, docs, refactors, tooling, the signing setup. If nothing user-visible changed, say so in one line.
- Call the speech feature "TTS".
- For the first release, a short paragraph on what the app is and its main features instead of the full history.
- No commit hashes or PR numbers.

Show the user the version (old → new) and the notes, and **stop until they approve** or ask for changes. Approval is for this release only.

## 4. Commit, tag, push

After the user approves:

1. Set the new version (`name+build`) in both places that hold it: the `version:` line of `app/pubspec.yaml`, and `appVersion` in `app/lib/core/app_info.dart` (what the app shows and logs; `app/test/app_version_test.dart` fails CI, and so the release, when they differ).
2. Commit only those two files: `Release <name>`, with the usual attribution trailer.
3. Write the tag message to a file in the scratchpad: first line `yx reader <name>`, a blank line, then the approved notes exactly. Tag with `git tag -a v<name> --cleanup=verbatim -F <file>` (verbatim keeps the `###` headings, which git would otherwise drop as comments).
4. Push both at once: `git push --atomic origin main v<name>`.

## 5. Follow the release

- Find the run: `gh run list --workflow release.yml --limit 1`, then `gh run watch <id> --exit-status`.
- Success: give the user the release's link (`gh release view v<name> --json url --jq .url`).
- Failure: show the failing step's log (`gh run view <id> --log-failed`) and stop. Don't delete or move tags, or push anything else, without asking: a tag the phones may have seen must not change silently.
