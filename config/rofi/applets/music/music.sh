#!/usr/bin/env bash

THEME="$HOME/.config/rofi/applets/music/style.rasi"

# ------------------------------------------------------------
# MPD
# ------------------------------------------------------------

status="$(mpc status 2>/dev/null)"

if [[ -z "$status" ]]; then
    title="MPD Offline"
else
    # Show the actual file name, e.g. synthwave.mp3
    title="$(mpc -f '%file%' current 2>/dev/null)"

    # Don't invent a song name if MPD has no current track
    title="${title:-}"
fi


# ------------------------------------------------------------
# Playback
# ------------------------------------------------------------

if [[ "$status" == *"[playing]"* ]]; then
    play="󰏤  Pause"
else
    play="󰐊  Play"
fi


# ------------------------------------------------------------
# Menu
# ------------------------------------------------------------

choice="$(
    printf '%s\n' \
        "$play" \
        "󰒮  Previous" \
        "󰒭  Next" \
        "󰄠  -10 seconds" \
        "󰄡  +10 seconds" \
        "󰄠  -30 seconds" \
        "󰄡  +30 seconds" \
        "󰝒  Seek to timestamp" \
        "󰑖  Repeat" \
        "󰒝  Random" |
    rofi \
        -dmenu \
        -theme "$THEME" \
        -p "" \
        -mesg "$title"
)"

[[ -z "$choice" ]] && exit 0


# ------------------------------------------------------------
# Actions
# ------------------------------------------------------------

case "$choice" in
    "$play")
        mpc toggle
        ;;

    "󰒮  Previous")
        mpc prev
        ;;

    "󰒭  Next")
        mpc next
        ;;

    "󰄠  -10 seconds")
        mpc seek -10
        ;;

    "󰄡  +10 seconds")
        mpc seek +10
        ;;

    "󰄠  -30 seconds")
        mpc seek -30
        ;;

    "󰄡  +30 seconds")
        mpc seek +30
        ;;

    "󰝒  Seek to timestamp")
        timestamp="$(
            rofi \
                -dmenu \
                -theme "$THEME" \
                -p "Seek" \
                -mesg "Timestamp"
        )"

        [[ -n "$timestamp" ]] && mpc seek "$timestamp"
        ;;

    "󰑖  Repeat")
        mpc repeat
        ;;

    "󰒝  Random")
        mpc random
        ;;
esac
