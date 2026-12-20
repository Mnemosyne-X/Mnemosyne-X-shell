#!/usr/bin/env bash
set -euo pipefail

# Open in kitty if launched outside a terminal
if [[ ${1:-} != "--run" && ! -t 1 ]]; then
    if command -v kitty >/dev/null 2>&1; then
        exec kitty --title "Argus :: Cleanup :: Temp" bash "$0" --run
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
LOG_FILE="$LOG_DIR/tmp-cleanup-$STAMP.log"

exec > >(tee -a "$LOG_FILE") 2>&1

section "ARGUS • TEMP CLEANUP"
info "Log file: $LOG_FILE"

section "CURRENT TEMP USAGE"
for p in /tmp /var/tmp; do
    if [[ -d "$p" ]]; then
        size="$(du -sh "$p" 2>/dev/null | awk '{print $1}')"
        info "$p : ${size:-unknown}"
    else
        warn "$p not found"
    fi
done

section "SAFE CLEANUP"
info "This uses systemd-tmpfiles, which follows the system's age rules."
info "It is safer than manually deleting files from /tmp."

if ask_yes_no "Run temp cleanup now?"; then
    sudo -v
    sudo systemd-tmpfiles --clean --prefix=/tmp --prefix=/var/tmp
    ok "systemd-tmpfiles cleanup completed."
else
    info "Skipped temp cleanup."
fi

section "POST-CLEANUP USAGE"
for p in /tmp /var/tmp; do
    if [[ -d "$p" ]]; then
        size="$(du -sh "$p" 2>/dev/null | awk '{print $1}')"
        info "$p : ${size:-unknown}"
    fi
done

ok "Temp cleanup finished."
info "Log saved to: $LOG_FILE"
