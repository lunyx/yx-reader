#!/usr/bin/env bash
# Decides whether the checked-out commit is a new release (.github/workflows/release.yml).
#
# Reads the version from app/pubspec.yaml and app/lib/core/app_info.dart and fails when they
# differ, or when its release notes (release-notes/<major>/<version>.md) are missing or empty.
# Then, against the repository's v* tags (fetch them first):
#   - tag v<version> exists: already released, nothing to do (release=false);
#   - else the version must be higher than every released one (release=true), or it fails.
# Prints release, version, tag and notes as key=value lines, also to $GITHUB_OUTPUT when set.
# Usage: tool/release_version.sh [repository root, default: this script's parent]
set -euo pipefail
root="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
cd "$root"

fail() { echo "::error::$1" >&2; exit 1; }

full=$(sed -n 's/^version: *\([^ ]*\).*/\1/p' app/pubspec.yaml)
[[ -n "$full" ]] || fail "No version: line in app/pubspec.yaml."
shown=$(sed -n "s/^const appVersion = '\([^']*\)';.*/\1/p" app/lib/core/app_info.dart)
[[ "$full" == "$shown" ]] || fail "app/pubspec.yaml has version $full but app/lib/core/app_info.dart has '$shown'. Set both."
version=${full%%+*}
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "Version $version isn't major.minor.patch."

notes="release-notes/${version%%.*}/$version.md"
[[ -s "$notes" ]] && grep -q '[^[:space:]]' "$notes" || fail "Release notes $notes are missing or empty."

tag="v$version"
release=true
if [[ -n "$(git tag -l "$tag")" ]]; then
  release=false
else
  latest=$(git tag -l 'v*' | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -1 || true)
  if [[ -n "$latest" && "$(printf '%s\n' "$latest" "$tag" | sort -V | tail -1)" != "$tag" ]]; then
    fail "Version $version is lower than the last release, ${latest#v}."
  fi
fi

out="release=$release
version=$version
tag=$tag
notes=$notes"
echo "$out"
if [[ -n "${GITHUB_OUTPUT:-}" ]]; then echo "$out" >> "$GITHUB_OUTPUT"; fi
