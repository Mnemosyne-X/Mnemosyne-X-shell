#!/usr/bin/env bash

VID_DIR="$HOME/Videos/Wallpapers"

FILE=$(find "$VID_DIR" -type f \
    \( -iname "*.mp4" -o -iname "*.mkv" -o -iname "*.webm" \) \
    | shuf -n 1)

[ -z "$FILE" ] && exit 1

pkill swaybg 2>/dev/null
pkill mpvpaper 2>/dev/null

mpvpaper \
    -o "--loop --no-audio --keepaspect-window=yes --vf=scale=-1:1200:force_original_aspect_ratio=decrease" \
    "*" \
    "$FILE" &
