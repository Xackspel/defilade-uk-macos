#!/bin/sh
# Package a clean release archive for GitHub Releases / Nexus Mods.
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="$(tr -d '[:space:]' < "$ROOT/mod/defilade_uk/VERSION")"
NAME="defilade-uk-macos-v${VERSION}"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

if [ ! -f "$ROOT/dist/libgodotsteam.macos.template_release.universal.dylib" ]; then
    echo "Building macOS proxy loader..."
    "$ROOT/loader/mac/build_mac.sh"
fi

mkdir -p "$STAGE/$NAME"
cp -R "$ROOT/dist" "$ROOT/loader" "$ROOT/mod" "$ROOT/scripts" "$ROOT/README.md" "$ROOT/LICENSE" "$STAGE/$NAME/"
rm -f "$STAGE/$NAME/dist/"*.zip

# Disable missing-string logging in the public release package by default
sed -i '' 's/^log_missing = true$/log_missing = false/' "$STAGE/$NAME/mod/defilade_uk/config.cfg"

OUT="$ROOT/dist/${NAME}.zip"
rm -f "$OUT"
(cd "$STAGE" && zip -rq "$OUT" "$NAME")
echo "OK $OUT"
