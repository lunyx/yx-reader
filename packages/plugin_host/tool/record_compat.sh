#!/usr/bin/env bash
# Re-records the compatibility suite against the live sites (a few polite
# requests per plugin). Responses are redacted before saving; failed runs
# save nothing. Usage: tool/record_compat.sh [plugin id]   (default: all)
set -euo pipefail
cd "$(dirname "$0")/.."
args=(test/compat/compat_test.dart)
[[ $# -gt 0 ]] && args+=(--plain-name "$1")
COMPAT_MODE=record tool/test.sh "${args[@]}"
