#!/bin/sh
# Build Universal 2 (arm64 + x86_64) macOS proxy dylib for Defilade UK.
set -eu

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
NAME="libgodotsteam.macos.template_release.universal.dylib"
OUT="$ROOT/dist/$NAME"
mkdir -p "$ROOT/dist"

# Distinct install_name so dlopen() of the original in ../Frameworks/ never collides.
clang -dynamiclib -O2 -Wall -Wextra -Werror -fvisibility=hidden \
  -arch arm64 -arch x86_64 -mmacosx-version-min=11.0 \
  -install_name @rpath/libdefilade_uk_loader.dylib \
  -I"$ROOT/loader/include" "$ROOT/loader/mac/proxy_mac.c" -o "$OUT"

codesign --force --sign - "$OUT"

# Self-checks
archs="$(lipo -archs "$OUT" | tr ' ' '\n' | sort | xargs)"
[ "$archs" = "arm64 x86_64" ] || { echo "unexpected archs: $archs" >&2; exit 1; }

deps="$(otool -L "$OUT" | grep "^$(printf '\t')" | grep -v -e '@rpath/libdefilade_uk_loader.dylib' -e '/usr/lib/libSystem.B.dylib' || true)"
[ -z "$deps" ] || { echo "unexpected dependencies:$deps" >&2; exit 1; }

exports="$(nm -gU "$OUT" | awk '{print $3}' | sort -u | xargs)"
[ "$exports" = "_defilade_uk_loader_version _godotsteam_init" ] || { echo "unexpected exports: $exports" >&2; exit 1; }

codesign -v "$OUT"
echo "OK $OUT"
