#!/usr/bin/env bash
# ~/.local/bin/argus/security/audit.sh
set -euo pipefail

if [[ ${1:-} != "--run" && ! -t 1 ]]; then
    if command -v kitty >/dev/null 2>&1; then
        exec kitty --title "Argus :: Security :: Audit" bash "$0" --run "$@"
    fi
fi
[[ ${1:-} == "--run" ]] && shift || true

source "$HOME/.local/bin/argus/lib/common.sh" 2>/dev/null || true

if ! declare -F section >/dev/null 2>&1; then
    section() { printf '\n%s\n%s\n' "$1" "──────────────────────────────────────────────"; }
fi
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
    printf ' ARGUS • SECURITY AUDIT\n'
    printf ' Host   : %s\n' "$(hostname)"
    printf ' User   : %s\n' "$USER"
    printf ' Kernel : %s\n' "$(uname -r)"
    printf ' Time   : %s\n' "$(date)"
    printf '%s\n' "======================================================="
}

REPORT="$(report_file security-audit)"
mkdir -p "$HOME/.local/share/argus/logs" "$HOME/.local/share/argus/reports"
exec > >(tee "$REPORT") 2>&1

banner
info "Report: $REPORT"

section "SYSTEM"
info "Hostname: $(hostname)"
info "Uptime  : $(uptime -p 2>/dev/null || true)"
info "OS      : $(grep '^PRETTY_NAME=' /etc/os-release 2>/dev/null | cut -d= -f2- | tr -d '"')"

section "FAILED SERVICES"
systemctl --failed --no-pager 2>/dev/null || warn "systemctl unavailable."

section "FIREWALL"
if command -v nft >/dev/null 2>&1; then
    if command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null; then
        info "nftables ruleset:"
        sudo -n nft list ruleset 2>/dev/null || warn "Could not read nftables ruleset."
    else
        warn "nftables present, but root access required to read full ruleset."
    fi
else
    info "nft command not found."
fi

if command -v ufw >/dev/null 2>&1; then
    info "ufw status:"
    sudo -n ufw status verbose 2>/dev/null || warn "ufw present, but status needs sudo or ufw is inactive."
fi

if command -v firewall-cmd >/dev/null 2>&1; then
    info "firewalld state:"
    firewall-cmd --state 2>/dev/null || warn "firewalld not active."
fi

section "LISTENING PORTS"
if command -v ss >/dev/null 2>&1; then
    all_listeners="$(ss -H -tulpn 2>/dev/null || true)"
    total="$(printf '%s\n' "$all_listeners" | sed '/^$/d' | wc -l | tr -d ' ')"
    exposed="$(printf '%s\n' "$all_listeners" | awk '$5 !~ /^(127\.|localhost|::1|\[::1\]|127\.0\.0\.53%lo)/ {c++} END {print c+0}')"
    loopback="$(printf '%s\n' "$all_listeners" | awk '$5 ~ /^(127\.|localhost|::1|\[::1\]|127\.0\.0\.53%lo)/ {c++} END {print c+0}')"

    info "Total listeners   : ${total:-0}"
    info "Loopback-only     : ${loopback:-0}"
    info "Potentially exposed: ${exposed:-0}"
    printf '\n%s\n' "$all_listeners"
else
    warn "ss command not found."
fi

section "SERVICE EXPOSURE"
print_svc() {
    local svc="$1" note="$2" active enabled
    active="$(systemctl is-active "$svc" 2>/dev/null || echo "missing")"
    enabled="$(systemctl is-enabled "$svc" 2>/dev/null || echo "missing")"
    printf '  %-24s %-10s %-10s %s\n' "$svc" "$active" "$enabled" "$note"
}

printf '  %-24s %-10s %-10s %s\n' "Service" "Active" "Enabled" "Notes"
printf '  %-24s %-10s %-10s %s\n' "-------" "------" "-------" "-----"

print_svc auditd "audit logging"
print_svc systemd-resolved "local resolver"
print_svc nextdns "DNS filtering"
print_svc tailscaled "VPN mesh"
print_svc NetworkManager "network control"

print_svc sshd "remote shell (exposure-prone)"
print_svc docker "container engine (exposure-prone)"
print_svc libvirtd "VM host (exposure-prone)"
print_svc avahi-daemon "mDNS discovery"
print_svc cups "printing"
print_svc rpcbind "RPC services"
print_svc nfs-server "file sharing"

section "VPN"
if command -v tailscale >/dev/null 2>&1; then
    if systemctl is-active --quiet tailscaled 2>/dev/null; then
        ok "tailscaled active"
        tailscale status 2>/dev/null | head -20 || true
    else
        warn "tailscaled service is not active."
    fi
else
    warn "tailscale command not found."
fi

if command -v wg >/dev/null 2>&1; then
    if ip -brief link 2>/dev/null | grep -Eq 'wg|tun|tailscale'; then
        info "WireGuard/TUN interfaces:"
        ip -brief link | grep -E 'wg|tun|tailscale' || true
        echo
        wg show 2>/dev/null || true
    else
        info "No WireGuard/TUN interfaces detected."
    fi
fi

section "KERNEL HARDENING"
if command -v sysctl >/dev/null 2>&1; then
    for k in \
        kernel.kptr_restrict \
        kernel.dmesg_restrict \
        kernel.yama.ptrace_scope \
        kernel.unprivileged_bpf_disabled \
        fs.protected_hardlinks \
        fs.protected_symlinks \
        kernel.unprivileged_userns_clone
    do
        v="$(sysctl -n "$k" 2>/dev/null || echo "unavailable")"
        printf '  %-34s %s\n' "$k" "$v"
    done
else
    warn "sysctl not available."
fi

section "CPU VULNERABILITIES"
if [[ -d /sys/devices/system/cpu/vulnerabilities ]]; then
    for f in /sys/devices/system/cpu/vulnerabilities/*; do
        [[ -e "$f" ]] || continue
        printf '  %-34s %s\n' "$(basename "$f")" "$(cat "$f" 2>/dev/null)"
    done
else
    warn "CPU vulnerability directory not present."
fi

section "SUDO / ROOT / USERS"
if command -v sudo >/dev/null 2>&1; then
    sudo -n -l >/dev/null 2>&1 && ok "sudo available for this user" || warn "sudo exists but non-interactive listing is unavailable."
    sudo -n passwd -S root 2>/dev/null || warn "Root account status requires sudo."
else
    warn "sudo not found."
fi

printf '\nUsers with UID >= 1000:\n'
getent passwd | awk -F: '$3>=1000 {printf "  %-20s uid=%s home=%s\n", $1, $3, $6}' || true

printf '\nUID 0 accounts:\n'
awk -F: '$3==0 {printf "  %s\n", $1}' /etc/passwd 2>/dev/null || true

section "SUMMARY"
ok "Security audit complete."
info "Saved to: $REPORT"

pause
