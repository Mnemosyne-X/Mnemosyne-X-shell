#!/usr/bin/env bash

theme="$HOME/.config/rofi/applets/clipboard/style.rasi"

choice=$(
    cliphist list | \
    rofi \
        -location 0 \
        -theme-str "window {location: center; anchor: center;}" \
        -dmenu \
        -theme "$theme"
)

[ -z "$choice" ] && exit 0

printf '%s' "$choice" | cliphist decode | wl-copy
