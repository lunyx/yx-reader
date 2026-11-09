#!/usr/bin/env bash
# Rebuilds lib/src/runtime/runtime_bundle.g.dart from js/. Needs Node 18+.
# Run after changing anything under js/, then commit the result.
set -euo pipefail
cd "$(dirname "$0")/../js"
npm ci --no-audit --no-fund
node build.mjs
