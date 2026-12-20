#!/usr/bin/env bash
set -euo pipefail

# Open in kitty if launched outside a terminal
if [[ ${1:-} != "--run" && ! -t 1 ]]; then
    if command -v kitty >/dev/null 2>&1; then
        exec kitty --title "Argus :: Cleanup :: System" bash "$0" --run
    fi
fi

[[ ${1:-} == "--run" ]] && shift || true

COMMON_LIB="$HOME/.local/bin/argus/lib/common.sh"
[[ -r "$COMMON_LIB" ]] && source "$COMMON_LIB"

# Fallback helpers if common.sh is still empty
if ! declare -F section >/dev/null 2>&1; then
    section() { printf '\n\033[1m== %s ==\033[0m\n' "$1"; }
fi
if ! declare -F ok >/dev/null 2>&1; then
    ok() { printf '  ✓ %s\n' "$1"; }
fi
if ! declare -F warn >/dev/null 2>&1; then
    warn() { printf '  ⚠ %s\n' "$1"; }
fi
if ! declare -F info >/dev/null 2>&1; then
    info() { printf '  • %s\n' "$1"; }
fi
if ! declare -F ask_yes_no >/dev/null 2>&1; then
    ask_yes_no() {
        local prompt="$1" reply
        read -r -p "$prompt [y/N]: " reply
        [[ "$reply" =~ ^[Yy]$ ]]
    }
fi

ARGUS_DIR="$HOME/.local/share/argus"
LOG_DIR="$ARGUS_DIR/logs"
REPORT_DIR="$ARGUS_DIR/reports"
mkdir -p "$LOG_DIR" "$REPORT_DIR"

STAMP="$(date +%F_%H%M%S)"
LOG_FILE="$LOG_DIR/system-cleanup-$STAMP.log"

exec > >(tee -a "$LOG_FILE") 2>&1

section "ARGUS • SYSTEM CLEANUP"
info "Log file: $LOG_FILE"

cache_dir="/var/cache/pacman/pkg"

section "PACKAGE CACHE"
if [[ -d "$cache_dir" ]]; then
    cache_size="$(du -sh "$cache_dir" 2>/dev/null | awk '{print $1}')"
    info "Current cache size: ${cache_size:-unknown}"
else
    warn "Pacman cache directory not found: $cache_dir"
fi

section "ORPHAN PACKAGES"
mapfile -t orphans < <(pacman -Qdtq 2>/dev/null || true)

if (( ${#orphans[@]} == 0 )); then
    ok "No orphan packages found."
else
    warn "Orphan packages found: ${#orphans[@]}"
    printf '\n'
    printf '  %s\n' "${orphans[@]}"
fi

section "CLEANUP OPTIONS"

if command -v paccache >/dev/null 2>&1; then
    info "Recommended cache cleanup tool: paccache"
    info "Safe mode keeps the 2 most recent versions of installed packages."
    if ask_yes_no "Clean package cache with paccache now?"; then
        sudo -v
        sudo paccache -rk2
        ok "Package cache cleaned with paccache."
    else
        info "Skipped cache cleanup."
    fi
else
    warn "paccache is not installed."
    warn "Fallback pacman -Sc is more aggressive than paccache."
    if ask_yes_no "Use pacman -Sc instead?"; then
        sudo -v
        sudo pacman -Sc
        ok "Package cache cleaned with pacman -Sc."
    else
        info "Skipped cache cleanup."
    fi
fi

if (( ${#orphans[@]} > 0 )); then
    printf '\n'
    warn "Removing orphan packages can remove things you still want."
    if ask_yes_no "Remove orphan packages now?"; then
        sudo -v
        sudo pacman -Rns --noconfirm "${orphans[@]}"
        ok "Orphan packages removed."
    else
        info "Skipped orphan removal."
    fi
fi

section "POST-CLEANUP STATUS"
if [[ -d "$cache_dir" ]]; then
    new_cache_size="$(du -sh "$cache_dir" 2>/dev/null | awk '{print $1}')"
    info "Cache size now: ${new_cache_size:-unknown}"
fi

ok "System cleanup finished."
info "Log saved to: $LOG_FILE"
