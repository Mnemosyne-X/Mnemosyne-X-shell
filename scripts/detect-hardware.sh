#!/usr/bin/env bash

set -euo pipefail

echo "=================================="
echo "       MNEMOSYNE-X SETUP"
echo "=================================="

if ! command -v hyprctl >/dev/null 2>&1; then
    echo "WARNING: hyprctl not found; skipping monitor detection."
    exit 0
fi

echo
echo "[ MONITORS DETECTED ]"
echo

if ! MONITORS=$(hyprctl -j monitors 2>/dev/null); then
    echo "WARNING: No active Hyprland session; skipping monitor detection."
    exit 0
fi

python3 -c '
import json
import sys

monitors = json.loads(sys.argv[1])

if not monitors:
    print("No monitors detected.")
    sys.exit(0)

for i, monitor in enumerate(monitors, 1):
    name = monitor.get("name")
    width = monitor.get("width")
    height = monitor.get("height")
    refresh = monitor.get("refreshRate", 0)
    scale = monitor.get("scale")
    x = monitor.get("x")
    y = monitor.get("y")

    print(f"Monitor {i}")
    print(f"  Name:        {name}")
    print(f"  Resolution:  {width}x{height}")
    print(f"  Refresh:     {refresh:.2f} Hz")
    print(f"  Scale:       {scale}")
    print(f"  Position:    {x}x{y}")
    print(f"  Focused:     {monitor.get(chr(102)+chr(111)+chr(99)+chr(117)+chr(115)+chr(101)+chr(100))}")
    print()
' "$MONITORS"
