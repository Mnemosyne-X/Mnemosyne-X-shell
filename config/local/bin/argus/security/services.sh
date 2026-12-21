#!/usr/bin/env bash
# ~/.local/bin/argus/security/services.sh
set -euo pipefail

if [[ ${1:-} != "--run" && ! -t 1 ]]; then
    if command -v kitty >/dev/null 2>&1; then
        exec kitty --title "Argus :: Security :: Services" bash "$0" --run "$@"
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
    printf ' ARGUS • SERVICE EXPOSURE\n'
    printf ' Host   : %s\n' "$(hostname)"
    printf ' User   : %s\n' "$USER"
    printf ' Time   : %s\n' "$(date)"
    printf '%s\n' "======================================================="
}

REPORT="$(report_file services)"
mkdir -p "$HOME/.local/share/argus/logs" "$HOME/.local/share/argus/reports"
exec > >(tee "$REPORT") 2>&1

banner
info "Report: $REPORT"

print_svc() {
    local svc="$1" note="$2" active enabled
    active="$(systemctl is-active "$svc" 2>/dev/null || echo "missing")"
    enabled="$(systemctl is-enabled "$svc" 2>/dev/null || echo "missing")"
    printf '  %-24s %-10s %-10s %s\n' "$svc" "$active" "$enabled" "$note"
}

section "FAILED SERVICES"
systemctl --failed --no-pager 2>/dev/null || warn "systemctl unavailable."

section "SECURITY-RELEVANT SERVICES"
printf '  %-24s %-10s %-10s %s\n' "Service" "Active" "Enabled" "Notes"
printf '  %-24s %-10s %-10s %s\n' "-------" "------" "-------" "-----"

print_svc auditd "audit logging"
print_svc systemd-resolved "local resolver"
print_svc nextdns "DNS filtering"
print_svc tailscaled "VPN mesh"
print_svc NetworkManager "network manager"

section "POTENTIALLY EXPOSED SERVICES"
print_svc sshd "remote shell"
print_svc docker "container engine"
print_svc libvirtd "virtualization host"
print_svc avahi-daemon "mDNS discovery"
print_svc cups "printing"
print_svc rpcbind "RPC services"
print_svc nfs-server "network file sharing"

section "USER SERVICES"
if systemctl --user --failed --no-pager 2>/dev/null | grep -q "0 loaded units listed"; then
    ok "No failed user services."
else
    systemctl --user --failed --no-pager 2>/dev/null || true
fi

section "SUMMARY"
ok "Service exposure audit complete."
info "Saved to: $REPORT"

pause
