#!/usr/bin/env bash
# Runs the plugin_services tests (see tool/flutter_test_with_jsf.sh at the repo root).
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
exec "$here/../../tool/flutter_test_with_jsf.sh" "$here" "$@"
