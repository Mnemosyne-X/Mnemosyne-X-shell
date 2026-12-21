#!/usr/bin/env bash
set -euo pipefail

dir="$HOME/.config/rofi/launcher"
theme="style-7"
ARGUS="$HOME/.local/bin/argus"

pick() {
    rofi -dmenu -i -p "$1" -theme "${dir}/${theme}.rasi"
}

run_script() {
    local script="$1"
    if [[ -x "$script" ]]; then
        "$script"
    else
        printf 'Missing script: %s\n' "$script"
        exit 1
    fi
}

main() {
    local category action

    category="$(
        printf '%s\n' \
            '(🛡)-(Security)' \
            '(🩺)-(Maintenance)' \
            '(📦)-(Packages)' \
            '(🧹)-(Cleanup)' \
            '(🌐)-(Network)' \
            '(🪵)-(Logs)' \
            | pick "Argus"
    )"

    [[ -z "${category:-}" ]] && exit 0

    case "$category" in
        '(🛡)-(Security)')
            action="$(
                printf '%s\n' \
                    'Audit' \
                    'Firewall' \
                    'Ports' \
                    'Services' \
                    'VPN' \
                    | pick "Security"
            )"
            case "$action" in
                'Audit')    run_script "$ARGUS/security/audit.sh" ;;
                'Firewall') run_script "$ARGUS/security/firewall.sh" ;;
                'Ports')    run_script "$ARGUS/security/ports.sh" ;;
                'Services') run_script "$ARGUS/security/services.sh" ;;
                'VPN')      run_script "$ARGUS/security/vpn.sh" ;;
            esac
            ;;

        '(🩺)-(Maintenance)')
            action="$(
                printf '%s\n' \
                    'Doctor' \
                    'Health' \
                    'Update' \
                    | pick "Maintenance"
            )"
            case "$action" in
                'Doctor') run_script "$ARGUS/maintenance/doctor.sh" ;;
                'Health') run_script "$ARGUS/maintenance/health.sh" ;;
                'Update') run_script "$ARGUS/maintenance/update.sh" ;;
            esac
            ;;

        '(📦)-(Packages)')
            action="$(
                printf '%s\n' \
                    'Cache' \
                    'Orphans' \
                    'Search' \
                    | pick "Packages"
            )"
            case "$action" in
                'Cache')   run_script "$ARGUS/packages/cache.sh" ;;
                'Orphans') run_script "$ARGUS/packages/orphans.sh" ;;
                'Search')  run_script "$ARGUS/packages/search.sh" ;;
            esac
            ;;

        '(🧹)-(Cleanup)')
            action="$(
                printf '%s\n' \
                    'System' \
                    'Tmp' \
                    | pick "Cleanup"
            )"
            case "$action" in
                'System') run_script "$ARGUS/cleanup/system.sh" ;;
                'Tmp')    run_script "$ARGUS/cleanup/tmp.sh" ;;
            esac
            ;;

        '(🌐)-(Network)')
            action="$(
                printf '%s\n' \
                    'Overview' \
                    'DNS' \
                    | pick "Network"
            )"
            case "$action" in
                'Overview') run_script "$ARGUS/network/overview.sh" ;;
                'DNS')      run_script "$ARGUS/network/dns.sh" ;;
            esac
            ;;

        '(🪵)-(Logs)')
            action="$(
                printf '%s\n' \
                    'Journal' \
                    | pick "Logs"
            )"
            case "$action" in
                'Journal') run_script "$ARGUS/logs/journal.sh" ;;
            esac
            ;;
    esac
}

main
