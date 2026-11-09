#!/usr/bin/env bash
# Runs `flutter test` in a package that uses the JS engine (jsf). `flutter test`
# doesn't build FFI plugins, so this builds jsf's native library once
# (CMake + a C compiler) and points jsf at it.
# Usage: tool/flutter_test_with_jsf.sh <package dir> [flutter test args...]
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
pkg="$1"; shift

case "$(uname -s)" in
  Linux*)  lib=libjsf.so ;;
  Darwin*) lib=libjsf.dylib ;;
  *) echo "On Windows, build jsf's src/ with CMake and set JSF_LIBRARY_PATH to jsf.dll, then run flutter test." >&2; exit 1 ;;
esac

cd "$root"
flutter pub get >/dev/null
jsf_src="$(cd "$root/packages/plugin_host" && dart run "$root/tool/jsf_src.dart")"
version="$(basename "$(dirname "$jsf_src")")"
build_dir="$root/.dart_tool/jsf-native/$version"
if [[ ! -f "$build_dir/$lib" ]]; then
  echo "Building $version native library..." >&2
  cmake -S "$jsf_src" -B "$build_dir" -DCMAKE_BUILD_TYPE=Release >/dev/null
  cmake --build "$build_dir" --config Release >/dev/null
fi
cd "$pkg"
JSF_LIBRARY_PATH="$build_dir/$lib" flutter test "$@"
