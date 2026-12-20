# ~/.local/bin/argus/security/vpn.sh
#!/usr/bin/env bash
set -euo pipefail

if [[ ${1:-} != "--run" && ! -t 1 ]]; then
    if command -v kitty >/dev/null 2>&1; then
        exec kitty --title "Argus :: Security :: VPN" bash "$0" --run "$@"
    fi
fi
[[ ${1:-} == "--run" ]] && shift || true

source "$HOME/.local/bin/argus/lib/common.sh" 2>/dev/null || true

if ! declare -F section >/dev/null 2>&1; then section() { printf '\n%s\n%s\n' "$1" "──────────────────────────────────────────────"; }; fi
if ! declare -F ok >/dev/null 2>&1; then ok() { printf '✓ %s\n' "$1"; }; fi
if ! declare -F info >/dev/null 2>&1; then info() { printf '• %s\n' "$1"; }; fi
if ! declare -F warn >/dev/null 2>&1; then warn() { printf '⚠ %s\n' "$1"; }; fi
if ! declare -F pause >/dev/null 2>&1; then pause() { read -r -p "Press Enter to continue..."; }; fi
if ! declare -F report_file >/dev/null 2>&1; then
    report_file() {
        mkdir -p "$HOME/.local/share/argus/reports"
        printf '%s/%s-%s.txt' "$HOME/.local/share/argus/reports" "$1" "$(date +%F_%H-%M-%S)"
    }
fi

banner() {
    printf '\n%s\n' "======================================================="
    printf ' ARGUS • VPN STATUS\n'
    printf ' Host   : %s\n' "$(hostname)"
    printf ' User   : %s\n' "$USER"
    printf ' Time   : %s\n' "$(date)"
    printf '%s\n' "======================================================="
}

REPORT="$(report_file vpn)"
mkdir -p "$HOME/.local/share/argus/logs" "$HOME/.local/share/argus/reports"
exec > >(tee "$REPORT") 2>&1

banner
info "Report: $REPORT"

section "TAILSCALE"
if command -v tailscale >/dev/null 2>&1; then
    if systemctl is-active --quiet tailscaled 2>/dev/null; then
        ok "tailscaled is active."
        tailscale status 2>/dev/null | head -20 || true
        printf '\n'
        tailscale ip -4 2>/dev/null || true
        tailscale ip -6 2>/dev/null || true
    else
        warn "tailscaled is installed but not active."
    fi
else
    warn "tailscale command not found."
fi

section "WIREGUARD / TUN INTERFACES"
if command -v ip >/dev/null 2>&1; then
    if ip -brief link 2>/dev/null | grep -Eq 'wg|tun|tailscale'; then
        ip -brief link | grep -E 'wg|tun|tailscale' || true
    else
        info "No wg/tun/tailscale interfaces detected."
    fi
else
    warn "ip command not found."
fi

section "WIREGUARD STATUS"
if command -v wg >/dev/null 2>&1; then
    wg show 2>/dev/null || info "No WireGuard interfaces reported."
else
    info "wg command not installed."
fi

section "SERVICE CHECK"
if systemctl list-unit-files tailscaled.service >/dev/null 2>&1; then
    printf '  %-12s active=%-8s enabled=%-10s\n' \
        "tailscaled" \
        "$(systemctl is-active tailscaled 2>/dev/null || echo missing)" \
        "$(systemctl is-enabled tailscaled 2>/dev/null || echo missing)"
fi

section "SUMMARY"
ok "VPN audit complete."
info "Saved to: $REPORT"

pause
