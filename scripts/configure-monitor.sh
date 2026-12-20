#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    echo "Error: Run this script inside a Hyprland session."
    exit 1
fi

command -v hyprctl >/dev/null || {
    echo "Error: hyprctl not found."
    exit 1
}

command -v python3 >/dev/null || {
    echo "Error: Python 3 not found."
    exit 1
}

exec python3 "$ROOT/scripts/configure-monitor.py"
