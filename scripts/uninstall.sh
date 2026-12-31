#!/bin/sh
# Cleanly uninstall Defilade UK from Steam's Defilade directory.
set -eu

GAME_DIR="${1:-$HOME/Library/Application Support/Steam/steamapps/common/Defilade}"
DYLIB_NAME="libgodotsteam.macos.template_release.universal.dylib"
DST_DYLIB="$GAME_DIR/Defilade.app/Contents/MacOS/$DYLIB_NAME"
MOD_DST="$GAME_DIR/defilade_uk"

if [ -f "$DST_DYLIB" ]; then
    if nm -gU "$DST_DYLIB" 2>/dev/null | grep -q "_defilade_uk_loader_version"; then
        rm -f "$DST_DYLIB"
        echo "Removed loader: $DST_DYLIB"
    else
        echo "Warning: $DST_DYLIB is not the Defilade UK loader; leaving untouched." >&2
    fi
else
    echo "Loader not installed."
fi

if [ -d "$MOD_DST" ]; then
    rm -rf "$MOD_DST"
    echo "Removed mod dir: $MOD_DST"
else
    echo "Mod dir not present."
fi

echo "Defilade UK uninstalled cleanly. Original game files were never modified."
