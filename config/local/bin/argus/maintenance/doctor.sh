#!/usr/bin/env bash
set -euo pipefail

if [[ ${1:-} != "--run" && ! -t 1 ]]; then
    if command -v kitty >/dev/null 2>&1; then
        exec kitty --title "Argus :: Maintenance :: Doctor" bash "$0" --run "$@"
    fi
fi

[[ ${1:-} == "--run" ]] && shift || true

source "$HOME/.local/bin/argus/lib/common.sh"

require hostname uname uptime df free journalctl systemctl pacman ss findmnt

REPORT="$(report_file doctor)"
exec > >(tee "$REPORT") 2>&1

argus_header
section "DOCTOR REPORT"

info "Report: $REPORT"

section "SYSTEM OVERVIEW"
info "Host   : $(hostname)"
info "Kernel : $(uname -r)"
info "Uptime : $(uptime -p)"
systemd-analyze time 2>/dev/null || warn "systemd-analyze time unavailable."

section "FILESYSTEM"
findmnt -rno TARGET,SOURCE,FSTYPE,OPTIONS / 2>/dev/null || true
df -h / /boot 2>/dev/null || df -h

section "MEMORY"
free -h

section "FAILED SERVICES"
systemctl --failed --no-pager || true

section "CURRENT BOOT ERRORS"
journalctl -b -p err --no-pager || true

section "CURRENT BOOT WARNINGS"
journalctl -b -p warning --no-pager || true

section "LISTENING PORTS"
ss -tulpn || true

section "PENDING UPDATES"
pacman -Qu 2>/dev/null || ok "No official repo updates pending."

section "ORPHAN PACKAGES"
orphans="$(pacman -Qdtq 2>/dev/null || true)"
if [[ -z "${orphans:-}" ]]; then
    ok "No orphan packages."
else
    warn "Orphan packages found:"
    printf '%s\n' "$orphans"
fi

section "JOURNAL USAGE"
journalctl --disk-usage 2>/dev/null || warn "Journal usage unavailable."

section "SUMMARY"
ok "Doctor report complete."
info "Report saved to: $REPORT"

pause
