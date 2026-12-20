#!/usr/bin/env bash
set -euo pipefail

if [[ ${1:-} != "--run" && ! -t 1 ]]; then
    if command -v kitty >/dev/null 2>&1; then
        exec kitty --title "Argus :: Network :: Overview" bash "$0" --run "$@"
    fi
fi

[[ ${1:-} == "--run" ]] && shift || true

source "$HOME/.local/bin/argus/lib/common.sh" 2>/dev/null || true

if ! declare -F argus_header >/dev/null 2>&1; then
    argus_header() {
        clear
        printf 'ARGUS • NETWORK OVERVIEW\n'
        printf 'Host: %s\n' "$(hostname)"
        printf 'User: %s\n' "$USER"
        printf 'Kernel: %s\n' "$(uname -r)"
        printf '\n'
    fi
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

require_cmd hostname uname uptime ip ss systemctl

ARGUS_DATA="$HOME/.local/share/argus"
LOG_DIR="$ARGUS_DATA/logs"
REPORT_DIR="$ARGUS_DATA/reports"
mkdir -p "$LOG_DIR" "$REPORT_DIR"

REPORT="$(report_file network-overview)"
exec > >(tee "$REPORT") 2>&1

argus_header
section "NETWORK OVERVIEW"
info "Report: $REPORT"

section "SYSTEM"
info "Host   : $(hostname)"
info "User   : $USER"
info "Kernel : $(uname -r)"
info "Uptime : $(uptime -p)"

section "INTERFACES"
ip -brief addr || warn "ip -brief addr failed."

section "ROUTES"
ip route || warn "ip route failed."

section "DEFAULT ROUTE"
default_route="$(ip route show default 2>/dev/null | head -n 1 || true)"
if [[ -n "$default_route" ]]; then
    info "$default_route"
else
    warn "No default route found."
fi

section "VPN / TUNNELS"
vpn_found=0
if ip -brief link 2>/dev/null | grep -Eqi 'wg|tun|tailscale'; then
    ip -brief link | grep -Ei 'wg|tun|tailscale' || true
    vpn_found=1
fi
if command -v tailscale >/dev/null 2>&1; then
    tailscale status 2>/dev/null | head -20 || true
    vpn_found=1
fi
if [[ "$vpn_found" -eq 0 ]]; then
    info "No obvious VPN/tunnel interfaces found."
fi

section "NETWORK SERVICES"
for svc in NetworkManager systemd-resolved nextdns tailscaled; do
    if systemctl is-active --quiet "$svc" 2>/dev/null; then
        ok "$svc is active"
    elif systemctl list-unit-files "$svc.service" >/dev/null 2>&1; then
        warn "$svc is installed but not active"
    else
        info "$svc not installed"
    fi
done

section "LISTENING PORTS"
ss -tulpn || warn "ss output unavailable."

section "DNS SUMMARY"
if command -v resolvectl >/dev/null 2>&1; then
    resolvectl dns 2>/dev/null || true
else
    warn "resolvectl not available."
fi

section "CONNECTIVITY HINT"
if ip route show default >/dev/null 2>&1; then
    gateway="$(ip route show default 2>/dev/null | awk '/default/ {print $3; exit}')"
    if [[ -n "${gateway:-}" ]]; then
        info "Default gateway: $gateway"
    fi
fi

ok "Network overview complete."
info "Saved to: $REPORT"

pause
