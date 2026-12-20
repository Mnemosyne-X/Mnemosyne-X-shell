#!/usr/bin/env bash

DIR="$HOME/Pictures/Screenshots"
mkdir -p "$DIR"

FILE="$DIR/$(date +'%Y-%m-%d_%H-%M-%S').png"

GEOM=$(slurp)

if [ $? -ne 0 ]; then
    exit 0
fi

if [ -z "$GEOM" ]; then
    grim "$FILE"
else
    grim -g "$GEOM" "$FILE"
fi

wl-copy < "$FILE"

notify-send "Screenshot" "Saved to $FILE"
