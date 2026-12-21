#!/usr/bin/env bash

dir="$HOME/.config/rofi/powerlauncher"
theme="style"

host=$(hostname)
uptime=$(uptime -p | sed 's/up //')

# Rofi launcher
rofi_cmd() {
    rofi \
        -dmenu \
        -theme "${dir}/${theme}.rasi" \
        -p "⏻ Power Menu" \
        -mesg "Apollo • Up $uptime"
}

# Confirmation dialog
confirm_cmd() {
    printf "Yes\nNo" | rofi \
        -dmenu \
        -theme "${dir}/${theme}.rasi" \
        -theme-str '
            window {
                width: 360px;
            }

            mainbox {
                orientation: vertical;
                children: [ "message", "listview" ];
            }

            listview {
                columns: 2;
                lines: 1;
                spacing: 12px;
            }

            element-text {
                horizontal-align: 0.5;
            }

            textbox {
                horizontal-align: 0.5;
            }
        ' \
        -p "" \
        -mesg "Sure?"
}

confirm() {
    [[ "$(confirm_cmd)" == "Yes" ]]
}

run_rofi() {
    cat <<EOF | rofi_cmd
󰌾
󰤄
󰒲
󰍃
󰜉
󰐥
EOF
}

choice="$(run_rofi)"

case "$choice" in

    "󰌾")
        if command -v hyprlock >/dev/null; then
            hyprlock
        elif command -v betterlockscreen >/dev/null; then
            betterlockscreen -l
        elif command -v swaylock >/dev/null; then
            swaylock
        elif command -v i3lock >/dev/null; then
            i3lock
        fi
        ;;

    "󰤄")
        if confirm; then
            playerctl pause 2>/dev/null
            systemctl suspend
        fi
        ;;

    "󰒲")
        if confirm; then
            systemctl hibernate
        fi
        ;;

    "󰍃")
        if confirm; then
            if [[ -n "$HYPRLAND_INSTANCE_SIGNATURE" ]]; then
                hyprctl dispatch exit
            elif [[ "$DESKTOP_SESSION" == "bspwm" ]]; then
                bspc quit
            elif [[ "$DESKTOP_SESSION" == "i3" ]]; then
                i3-msg exit
            elif [[ "$DESKTOP_SESSION" == "openbox" ]]; then
                openbox --exit
            elif [[ "$DESKTOP_SESSION" == "plasma" ]]; then
                qdbus org.kde.ksmserver /KSMServer logout 0 0 0
            fi
        fi
        ;;

    "󰜉")
        if confirm; then
            systemctl reboot
        fi
        ;;

    "󰐥")
        if confirm; then
            systemctl poweroff
        fi
        ;;

esac
