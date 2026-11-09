#!/usr/bin/env bash
# Downloads the plugin builds used by the spike. HTTP fixtures are recorded
# on the first test run (a handful of polite requests) and replayed after.
set -euo pipefail
cd "$(dirname "$0")"
base=https://raw.githubusercontent.com/lnreader/lnreader-plugins/plugins/v3.0.0/.js/src/plugins/english
mkdir -p fixtures/plugins
curl -sSfo fixtures/plugins/anf.js "$base/AllNovelFull%5Breadnovelfull%5D.js"
curl -sSfo fixtures/plugins/wuxiaworld.js "$base/wuxiaworld.js"
(cd jsbundle && npm ci && npx esbuild entry.js --bundle --minify --format=iife --target=es2020 \
  --platform=neutral --main-fields=browser,module,main --outfile=libs.js && \
  npx esbuild poly.js --bundle --minify --format=iife --target=es2020 \
  --platform=neutral --main-fields=browser,module,main --outfile=poly.out.js)
