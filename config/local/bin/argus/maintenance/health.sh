#!/usr/bin/env bash
set -euo pipefail

if [[ ${1:-} != "--run" && ! -t 1 ]]; then
    if command -v kitty >/dev/null 2>&1; then
        exec kitty --title "Argus :: Maintenance :: Health" bash "$0" --run "$@"
    fi
fi

[[ ${1:-} == "--run" ]] && shift || true

source "$HOME/.local/bin/argus/lib/common.sh"

require hostname uname uptime df free journalctl systemctl pacman

REPORT="$(report_file health)"
exec > >(tee "$REPORT") 2>&1

argus_header
section "HEALTH SNAPSHOT"

info "Report: $REPORT"

section "SYSTEM"
info "Host   : $(hostname)"
info "Kernel : $(uname -r)"
info "Uptime : $(uptime -p)"

section "STORAGE"
df -h / /boot 2>/dev/null || df -h
ok "Storage information collected."

section "MEMORY"
free -h
ok "Memory information collected."

section "BOOT TIME"
systemd-analyze time 2>/dev/null || warn "systemd-analyze time unavailable."

section "FAILED SERVICES"
if systemctl --failed --no-pager | grep -q "0 loaded units listed"; then
    ok "No failed services."
else
    systemctl --failed --no-pager
fi

section "PENDING UPDATES"
updates="$(pacman -Qu 2>/dev/null || true)"
updates="$(echo "$updates" | wc -l | tr -d ' ')"
if [[ "${updates:-0}" -eq 0 ]]; then
    ok "System is up to date."
else
    warn "Pending official repo updates: $updates"
    pacman -Qu 2>/dev/null || true
fi

section "JOURNAL SIZE"
journalctl --disk-usage 2>/dev/null || warn "Journal usage unavailable."

section "SUMMARY"
ok "Health snapshot complete."
info "Report saved to: $REPORT"

pause
