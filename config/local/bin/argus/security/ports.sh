# ~/.local/bin/argus/security/ports.sh
#!/usr/bin/env bash
set -euo pipefail

if [[ ${1:-} != "--run" && ! -t 1 ]]; then
    if command -v kitty >/dev/null 2>&1; then
        exec kitty --title "Argus :: Security :: Ports" bash "$0" --run "$@"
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
    printf ' ARGUS • OPEN PORTS\n'
    printf ' Host   : %s\n' "$(hostname)"
    printf ' User   : %s\n' "$USER"
    printf ' Time   : %s\n' "$(date)"
    printf '%s\n' "======================================================="
}

REPORT="$(report_file ports)"
mkdir -p "$HOME/.local/share/argus/logs" "$HOME/.local/share/argus/reports"
exec > >(tee "$REPORT") 2>&1

banner
info "Report: $REPORT"

if ! command -v ss >/dev/null 2>&1; then
    warn "ss command not found."
    pause
    exit 0
fi

LIST="$(ss -H -tulpn 2>/dev/null || true)"
TOTAL="$(printf '%s\n' "$LIST" | sed '/^$/d' | wc -l | tr -d ' ')"
EXPOSED="$(printf '%s\n' "$LIST" | awk '$5 !~ /^(127\.|localhost|::1|\[::1\|127\.0\.0\.53%lo)/ {c++} END {print c+0}')"
LOOPBACK="$(printf '%s\n' "$LIST" | awk '$5 ~ /^(127\.|localhost|::1|\[::1\]|127\.0\.0\.53%lo)/ {c++} END {print c+0}')"

section "SUMMARY"
info "Total listeners   : ${TOTAL:-0}"
info "Loopback-only     : ${LOOPBACK:-0}"
info "Potentially exposed: ${EXPOSED:-0}"

section "ALL LISTENERS"
printf '%s\n' "$LIST"

section "NETWORK-FACING LISTENERS"
printf '%s\n' "$LIST" | awk '$5 !~ /^(127\.|localhost|::1|\[::1\]|127\.0\.0\.53%lo)/ {print}' || true

section "NOTES"
info "Loopback listeners are usually fine."
warn "Wildcard listeners (0.0.0.0 / [::]) deserve attention."

section "SUMMARY"
ok "Port audit complete."
info "Saved to: $REPORT"

pause
