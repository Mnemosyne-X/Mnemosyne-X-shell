#!/usr/bin/env bash

source "$HOME/.local/bin/argus/lib/common.sh"

require journalctl systemctl

argus_header

section "Journal Report"

REPORT="$(report_file journal)"

info "Creating report..."

{

echo "======================================================="
echo "ARGUS JOURNAL REPORT"
echo "Generated : $(date)"
echo "Host      : $(hostname)"
echo "Kernel    : $(uname -r)"
echo "======================================================="
echo

echo "================ FAILED SERVICES ======================"
systemctl --failed --no-pager
echo

echo "================ CURRENT BOOT ERRORS =================="
journalctl -b -p err --no-pager
echo

echo "================ CURRENT BOOT WARNINGS ================"
journalctl -b -p warning --no-pager
echo

echo "================ KERNEL ==============================="
journalctl -k -b --no-pager
echo

echo "================ LAST 100 JOURNAL LINES ==============="
journalctl -b -n 100 --no-pager
echo

echo "================ DISK USAGE ============================"
journalctl --disk-usage
echo

echo "================ END =================================="

} > "$REPORT"

ok "Report saved"

echo
echo "$REPORT"
echo

pause
