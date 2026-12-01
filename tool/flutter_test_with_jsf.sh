#!/usr/bin/env bash
# Runs `flutter test` in a package that uses the JS engine (jsf). `flutter test`
# doesn't build FFI plugins, so this points jsf at its native library: on Linux
# and macOS built once here (CMake + a C compiler), on Windows the prebuilt DLL
# the package ships. Plain `flutter test` fails every test that loads a plugin.
# Run it from Git Bash on Windows.
# Usage: tool/flutter_test_with_jsf.sh <package dir> [flutter test args...]
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
pkg="$1"; shift

case "$(uname -s)" in
  Linux*)  lib=libjsf.so ;;
  Darwin*) lib=libjsf.dylib ;;
  MINGW*|MSYS*|CYGWIN*) lib=jsf.dll ;;
  *) echo "Unsupported system: $(uname -s)" >&2; exit 1 ;;
esac

cd "$root"
flutter pub get >/dev/null
jsf_src="$(cd "$root/packages/plugin_host" && dart run "$root/tool/jsf_src.dart")"
if [[ "$lib" == jsf.dll ]]; then
  # The package ships a Windows build (its src/ doesn't compile with MSVC).
  cd "$pkg"
  JSF_LIBRARY_PATH="$(cygpath -w "$(cygpath -u "$jsf_src")/../windows/jsf.dll")" flutter test "$@"
  exit
fi
version="$(basename "$(dirname "$jsf_src")")"
build_dir="$root/.dart_tool/jsf-native/$version"
if [[ ! -f "$build_dir/$lib" ]]; then
  echo "Building $version native library..." >&2
  cmake -S "$jsf_src" -B "$build_dir" -DCMAKE_BUILD_TYPE=Release >/dev/null
  cmake --build "$build_dir" --config Release >/dev/null
fi
cd "$pkg"
JSF_LIBRARY_PATH="$build_dir/$lib" flutter test "$@"
