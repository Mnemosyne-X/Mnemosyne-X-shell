#!/usr/bin/env bash
# ~/.local/bin/argus/security/firewall.sh
set -euo pipefail

if [[ ${1:-} != "--run" && ! -t 1 ]]; then
    if command -v kitty >/dev/null 2>&1; then
        exec kitty --title "Argus :: Security :: Firewall" bash "$0" --run "$@"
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
    printf ' ARGUS • FIREWALL STATUS\n'
    printf ' Host   : %s\n' "$(hostname)"
    printf ' User   : %s\n' "$USER"
    printf ' Time   : %s\n' "$(date)"
    printf '%s\n' "======================================================="
}

REPORT="$(report_file firewall)"
mkdir -p "$HOME/.local/share/argus/logs" "$HOME/.local/share/argus/reports"
exec > >(tee "$REPORT") 2>&1

banner
info "Report: $REPORT"

section "DETECTED FIREWALL FRAMES"
found=0

if command -v nft >/dev/null 2>&1; then
    found=1
    info "nftables found."
    if command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null; then
        sudo -n nft list ruleset 2>/dev/null || warn "Could not read nftables ruleset."
    else
        warn "Reading nftables ruleset needs sudo."
    fi
fi

if command -v ufw >/dev/null 2>&1; then
    found=1
    info "ufw found."
    sudo -n ufw status verbose 2>/dev/null || warn "Could not read ufw status without sudo."
fi

if command -v firewall-cmd >/dev/null 2>&1; then
    found=1
    info "firewalld found."
    firewall-cmd --state 2>/dev/null || warn "firewalld not active."
    firewall-cmd --list-all 2>/dev/null || true
fi

if [[ "$found" -eq 0 ]]; then
    warn "No firewall framework detected."
fi

section "SERVICE STATE"
for svc in nftables ufw firewalld; do
    if systemctl list-unit-files "${svc}.service" >/dev/null 2>&1; then
        printf '  %-12s active=%-8s enabled=%-10s\n' \
            "$svc" \
            "$(systemctl is-active "$svc" 2>/dev/null || echo missing)" \
            "$(systemctl is-enabled "$svc" 2>/dev/null || echo missing)"
    fi
done

section "NETWORK LISTENER HINT"
if command -v ss >/dev/null 2>&1; then
    ss -H -tulpn 2>/dev/null | awk '$5 !~ /^(127\.|localhost|::1|\[::1\]|127\.0\.0\.53%lo)/ {print}' || true
else
    warn "ss command not found."
fi

section "SUMMARY"
ok "Firewall status check complete."
info "Saved to: $REPORT"

pause
