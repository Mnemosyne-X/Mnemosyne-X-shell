#!/usr/bin/env bash
set -euo pipefail

if [[ ${1:-} != "--run" && ! -t 1 ]]; then
    if command -v kitty >/dev/null 2>&1; then
        exec kitty --title "Argus :: Network :: DNS" bash "$0" --run "$@"
    fi
fi

[[ ${1:-} == "--run" ]] && shift || true

source "$HOME/.local/bin/argus/lib/common.sh" 2>/dev/null || true

if ! declare -F argus_header >/dev/null 2>&1; then
    argus_header() {
        clear
        printf 'ARGUS • DNS\n'
        printf 'Host: %s\n' "$(hostname)"
        printf 'User: %s\n' "$USER"
        printf 'Kernel: %s\n' "$(uname -r)"
        printf '\n'
    }
fi

if ! declare -F section >/dev/null 2>&1; then
    section() { printf '\n== %s ==\n' "$1"; }
fi
if ! declare -F ok >/dev/null 2>&1; then
    ok() { printf '✓ %s\n' "$1"; }
fi
if ! declare -F info >/dev/null 2>&1; then
    info() { printf '• %s\n' "$1"; }
fi
if ! declare -F warn >/dev/null 2>&1; then
    warn() { printf '⚠ %s\n' "$1"; }
fi
if ! declare -F pause >/dev/null 2>&1; then
    pause() { read -r -p "Press Enter to continue..."; }
fi
if ! declare -F report_file >/dev/null 2>&1; then
    report_file() {
        mkdir -p "$HOME/.local/share/argus/reports"
        printf '%s/%s-%s.txt' \
            "$HOME/.local/share/argus/reports" \
            "$1" \
            "$(date +%F_%H-%M-%S)"
    }
fi

require_cmd() {
    for cmd in "$@"; do
        command -v "$cmd" >/dev/null 2>&1 || {
            printf 'Missing dependency: %s\n' "$cmd" >&2
            exit 1
        }
    done
}

require_cmd hostname uname resolvectl systemctl ss cat grep awk sed

ARGUS_DATA="$HOME/.local/share/argus"
LOG_DIR="$ARGUS_DATA/logs"
REPORT_DIR="$ARGUS_DATA/reports"
mkdir -p "$LOG_DIR" "$REPORT_DIR"

REPORT="$(report_file dns)"
exec > >(tee "$REPORT") 2>&1

argus_header
section "DNS OVERVIEW"
info "Report: $REPORT"

section "RESOLVER BACKEND"
info "/etc/resolv.conf -> $(readlink -f /etc/resolv.conf 2>/dev/null || echo unknown)"
if [[ -r /etc/resolv.conf ]]; then
    sed -n '1,40p' /etc/resolv.conf
else
    warn "/etc/resolv.conf is not readable."
fi

section "SYSTEMD-RESOLVED"
if systemctl is-active --quiet systemd-resolved 2>/dev/null; then
    ok "systemd-resolved is active."
else
    warn "systemd-resolved is not active."
fi

section "NEXTDNS"
if command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet nextdns 2>/dev/null; then
    ok "nextdns service is active."
elif command -v systemctl >/dev/null 2>&1 && systemctl list-unit-files nextdns.service >/dev/null 2>&1; then
    warn "nextdns service exists but is not active."
else
    info "nextdns service not found."
fi

section "RESOLVER STATE"
resolvectl status 2>/dev/null || warn "resolvectl status unavailable."

section "LISTENING DNS PORTS"
ss -tulpn 2>/dev/null | awk '/:53[[:space:]]/ {print}' || warn "No DNS listeners detected or ss output unavailable."

section "ACTIVE DNS SERVERS BY LINK"
resolvectl dns 2>/dev/null || true

section "NAME RESOLUTION TEST"
if getent ahosts archlinux.org >/dev/null 2>&1; then
    ok "Name resolution works."
    getent ahosts archlinux.org | head -5
else
    warn "Name resolution test failed."
fi

ok "DNS report complete."
info "Saved to: $REPORT"

pause
