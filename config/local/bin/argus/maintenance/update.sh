#!/usr/bin/env bash
set -euo pipefail

if [[ ${1:-} != "--run" && ! -t 1 ]]; then
    if command -v kitty >/dev/null 2>&1; then
        exec kitty --title "Argus :: Maintenance :: Update" bash "$0" --run "$@"
    fi
fi

[[ ${1:-} == "--run" ]] && shift || true

source "$HOME/.local/bin/argus/lib/common.sh"

require hostname uname pacman
command -v sudo >/dev/null 2>&1 || { error "sudo not found."; exit 1; }

AUR_HELPER=""
for helper in paru yay; do
    if command -v "$helper" >/dev/null 2>&1; then
        AUR_HELPER="$helper"
        break
    fi
done

REPORT="$(report_file update)"
exec > >(tee "$REPORT") 2>&1

argus_header
section "UPDATE"

info "Report: $REPORT"

section "AVAILABLE UPDATES"
repo_updates="$(pacman -Qu 2>/dev/null || true)"
repo_count="$(printf '%s\n' "$repo_updates" | sed '/^$/d' | wc -l | tr -d ' ')"

if [[ "${repo_count:-0}" -eq 0 ]]; then
    ok "No official repo updates pending."
else
    warn "Official repo updates: $repo_count"
    printf '%s\n' "$repo_updates"
fi

if [[ -n "$AUR_HELPER" ]]; then
    aur_updates="$("$AUR_HELPER" -Qua 2>/dev/null || true)"
    aur_count="$(printf '%s\n' "$aur_updates" | sed '/^$/d' | wc -l | tr -d ' ')"

    if [[ "${aur_count:-0}" -eq 0 ]]; then
        ok "No AUR updates pending via $AUR_HELPER."
    else
        warn "AUR updates via $AUR_HELPER: $aur_count"
        printf '%s\n' "$aur_updates"
    fi
fi

printf '\n'

if [[ "${repo_count:-0}" -eq 0 ]] && [[ -z "$AUR_HELPER" || "${aur_count:-0}" -eq 0 ]]; then
    ok "System appears up to date."
    pause
    exit 0
fi

if ! confirm "Proceed with update now?"; then
    info "Update cancelled."
    pause
    exit 0
fi

section "RUNNING UPDATE"

sudo -v

if [[ -n "$AUR_HELPER" ]] && [[ "${aur_count:-0}" -gt 0 ]]; then
    info "Using $AUR_HELPER for full update."
    "$AUR_HELPER" -Syu
else
    info "Using pacman for official repository updates."
    sudo pacman -Syu
fi

section "POST-UPDATE"
ok "Update completed."
info "Report saved to: $REPORT"

pause
