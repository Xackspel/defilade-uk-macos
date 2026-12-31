#!/bin/sh
# Print the top untranslated strings captured by Defilade UK.
set -eu
FILE="$HOME/Library/Application Support/Godot/app_userdata/Defilade/defilade_uk/misses_uk.tsv"
if [ ! -f "$FILE" ]; then
    echo "No misses file yet. Launch the game with Defilade UK installed first."
    exit 0
fi
head -n "${1:-50}" "$FILE"
