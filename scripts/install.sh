#!/bin/sh
# Install Defilade UK macOS loader + mod into Steam's Defilade directory.
# Zero original game files are modified or renamed.
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GAME_DIR="${1:-$HOME/Library/Application Support/Steam/steamapps/common/Defilade}"
APP_DIR="$GAME_DIR/Defilade.app"
MACOS_DIR="$APP_DIR/Contents/MacOS"
FW_DIR="$APP_DIR/Contents/Frameworks"
DYLIB_NAME="libgodotsteam.macos.template_release.universal.dylib"
SRC_DYLIB="$ROOT/dist/$DYLIB_NAME"
DST_DYLIB="$MACOS_DIR/$DYLIB_NAME"
MOD_SRC="$ROOT/mod/defilade_uk"
MOD_DST="$GAME_DIR/defilade_uk"

if [ ! -d "$APP_DIR" ]; then
    echo "Error: Defilade.app not found at: $APP_DIR" >&2
    exit 1
fi
if [ ! -f "$FW_DIR/$DYLIB_NAME" ]; then
    echo "Error: Original $DYLIB_NAME not found in $FW_DIR" >&2
    exit 1
fi

if [ ! -f "$SRC_DYLIB" ]; then
    echo "Building macOS proxy loader..."
    "$ROOT/loader/mac/build_mac.sh"
fi

# Safety check: if something else is already installed at DST_DYLIB, refuse to overwrite
if [ -f "$DST_DYLIB" ]; then
    if ! nm -gU "$DST_DYLIB" 2>/dev/null | grep -q "_defilade_uk_loader_version"; then
        echo "Error: $DST_DYLIB already exists and is NOT the Defilade UK loader." >&2
        exit 1
    fi
fi

echo "Installing proxy dylib to $DST_DYLIB..."
cp "$SRC_DYLIB" "$DST_DYLIB"
xattr -dr com.apple.quarantine "$DST_DYLIB" 2>/dev/null || true
codesign --force --sign - "$DST_DYLIB" >/dev/null 2>&1 || true

echo "Installing mod files to $MOD_DST..."
mkdir -p "$MOD_DST"
cp -R "$MOD_SRC/" "$MOD_DST/"
xattr -dr com.apple.quarantine "$MOD_DST" 2>/dev/null || true

echo ""
echo "Done! Defilade UK is installed."
echo "Launch Defilade from Steam as usual."
echo "Hotkeys in game:"
echo "  F7 - reload messages_uk.json & patterns_uk.json"
echo "  F8 - toggle Ukrainian / English live"
echo ""
echo "Untranslated UI strings are logged to:"
echo "  $HOME/Library/Application Support/Godot/app_userdata/Defilade/defilade_uk/misses_uk.tsv"
