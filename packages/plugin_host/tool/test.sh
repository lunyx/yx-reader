#!/usr/bin/env bash
# Runs the plugin_host tests. `flutter test` doesn't build FFI plugins, so this
# builds jsf's native library once (CMake + a C compiler) and points jsf at it.
# Usage: tool/test.sh [flutter test args...]
set -euo pipefail
cd "$(dirname "$0")/.."

case "$(uname -s)" in
  Linux*)  lib=libjsf.so ;;
  Darwin*) lib=libjsf.dylib ;;
  *) echo "On Windows, build jsf's src/ with CMake and set JSF_LIBRARY_PATH to jsf.dll, then run flutter test." >&2; exit 1 ;;
esac

flutter pub get >/dev/null
jsf_src="$(dart run tool/jsf_src.dart)"
version="$(basename "$(dirname "$jsf_src")")"
build_dir=".dart_tool/plugin_host/$version"
if [[ ! -f "$build_dir/$lib" ]]; then
  echo "Building $version native library..." >&2
  cmake -S "$jsf_src" -B "$build_dir" -DCMAKE_BUILD_TYPE=Release >/dev/null
  cmake --build "$build_dir" --config Release >/dev/null
fi
JSF_LIBRARY_PATH="$PWD/$build_dir/$lib" flutter test "$@"
