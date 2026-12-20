#!/usr/bin/env python3

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TARGET = ROOT / "config/hypr/config/monitors.lua"


def fail(message):
    sys.exit(f"\nError: {message}")


def ask(prompt, default):
    value = input(f"{prompt} [{default}]: ").strip()
    return value or str(default)


def lua_string(value):
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def number(value):
    return f"{value:.10g}"


def normalize_mode(mode):
    return re.sub(r"Hz$", "", str(mode).strip())


def detect_monitors():
    try:
        result = subprocess.run(
            ["hyprctl", "-j", "monitors"],
            capture_output=True,
            text=True,
            check=True,
        )
        monitors = json.loads(result.stdout)
    except FileNotFoundError:
        fail("hyprctl not found. Run this inside a Hyprland session.")
    except subprocess.CalledProcessError as error:
        fail(error.stderr.strip() or "Could not query Hyprland.")
    except json.JSONDecodeError:
        fail("Hyprland returned invalid monitor data.")

    if not monitors:
        fail("No active monitors detected.")

    return monitors


def select_mode(monitor):
    modes = list(dict.fromkeys(
        normalize_mode(mode)
        for mode in monitor.get("availableModes", [])
    ))

    current_resolution = f'{monitor["width"]}x{monitor["height"]}'
    current_refresh = float(monitor.get("refreshRate", 0))

    if not modes:
        modes = [
            f"{current_resolution}@{current_refresh:.3f}"
        ]

    current_index = next(
        (
            i for i, mode in enumerate(modes)
            if mode.startswith(current_resolution + "@")
            and abs(float(mode.split("@")[1]) - current_refresh) < 0.1
        ),
        0,
    )

    print("\nAvailable modes:")
    for i, mode in enumerate(modes, 1):
        marker = "  < current" if i - 1 == current_index else ""
        print(f"  {i}. {mode}{marker}")

    while True:
        choice = ask("Select mode", current_index + 1)
        if choice.isdigit() and 1 <= int(choice) <= len(modes):
            return modes[int(choice) - 1]
        print("Invalid selection. Try again.")


def select_scale(monitor):
    current = monitor.get("scale", 1)

    while True:
        value = ask("Display scale (0.5 - 3.0)", current)
        try:
            scale = float(value)
            if 0.5 <= scale <= 3.0:
                return scale
        except ValueError:
            pass
        print("Enter a valid scale between 0.5 and 3.0.")


def parse_resolution(mode):
    match = re.match(r"(\d+)x(\d+)@", mode)
    if not match:
        fail(f"Could not understand monitor mode: {mode}")
    return int(match.group(1)), int(match.group(2))


def configure_monitors(monitors):
    configured = []

    for index, monitor in enumerate(monitors, 1):
        print("\n" + "=" * 45)
        print(f"Monitor {index}: {monitor['name']}")
        print(
            f"Current: {monitor['width']}x{monitor['height']} "
            f"@ {monitor.get('refreshRate', 0):.3f} Hz"
        )
        print(f"Current scale: {monitor.get('scale', 1)}")

        mode = select_mode(monitor)
        scale = select_scale(monitor)

        configured.append({
            "name": monitor["name"],
            "mode": mode,
            "scale": scale,
            "current_x": int(monitor.get("x", 0)),
            "current_y": int(monitor.get("y", 0)),
        })

    return configured


def configure_layout(configured):
    print("\n" + "=" * 45)
    print("MONITOR ARRANGEMENT")
    print("  1. Preserve current positions")
    print("  2. Horizontal (left to right)")
    print("  3. Vertical (top to bottom)")
    print("  4. Enter positions manually")

    choice = ask("Select arrangement", "1")

    if choice == "1":
        for monitor in configured:
            monitor["x"] = monitor["current_x"]
            monitor["y"] = monitor["current_y"]

    elif choice in ("2", "3"):
        offset = 0

        for monitor in configured:
            width, height = parse_resolution(monitor["mode"])
            logical_width = round(width / monitor["scale"])
            logical_height = round(height / monitor["scale"])

            if choice == "2":
                monitor["x"] = offset
                monitor["y"] = 0
                offset += logical_width
            else:
                monitor["x"] = 0
                monitor["y"] = offset
                offset += logical_height

    elif choice == "4":
        for monitor in configured:
            print(f"\n{monitor['name']}")
            monitor["x"] = int(ask("X position", monitor["current_x"]))
            monitor["y"] = int(ask("Y position", monitor["current_y"]))

    else:
        fail("Invalid arrangement selection.")


def generate_lua(configured):
    lines = [
        "-- Mnemosyne-X monitor configuration",
        "-- Generated by scripts/configure-monitor.py",
        "-- You can edit this file manually.",
        "",
        "---@module 'hl'",
        "",
    ]

    for monitor in configured:
        lines.extend([
            "hl.monitor({",
            f"    output   = {lua_string(monitor['name'])},",
            f"    mode     = {lua_string(monitor['mode'])},",
            f"    position = {lua_string(str(monitor['x']) + 'x' + str(monitor['y']))},",
            f"    scale    = {number(monitor['scale'])},",
            "})",
            "",
        ])

    return "\n".join(lines)


def validate_lua(path, content):
    # Basic structural checks, independent of external Lua packages.
    if content.count("hl.monitor({") != content.count("\n})"):
        fail("Generated Lua has an invalid monitor block structure.")

    parser = shutil.which("luac") or shutil.which("lua")

    if not parser:
        print("Warning: Lua interpreter not found; using structural validation only.")
        return

    if Path(parser).name == "luac":
        command = [parser, "-p", str(path)]
    else:
        command = [
            parser,
            "-e",
            f"local f,e=loadfile({lua_string(str(path))}); "
            "if not f then io.stderr:write(e); os.exit(1) end",
        ]

    result = subprocess.run(command, capture_output=True, text=True)

    if result.returncode != 0:
        fail(f"Lua validation failed:\n{result.stderr.strip()}")


def save_configuration(content):
    if not TARGET.is_file():
        fail(f"Target configuration does not exist: {TARGET}")

    temp_path = None

    try:
        original_mode = TARGET.stat().st_mode & 0o7777

        with tempfile.NamedTemporaryFile(
            mode="w",
            encoding="utf-8",
            dir=TARGET.parent,
            prefix=".monitors-",
            suffix=".lua",
            delete=False,
        ) as temporary:
            temporary.write(content)
            temporary.flush()
            os.fsync(temporary.fileno())
            temp_path = Path(temporary.name)

        # Preserve the original configuration's permissions.
        os.chmod(temp_path, original_mode)

        # Validate before touching the original configuration.
        validate_lua(temp_path, content)

        # Microsecond timestamp plus collision protection.
        timestamp = datetime.now().strftime("%Y%m%d-%H%M%S-%f")
        backup = TARGET.with_name(
            f"{TARGET.name}.bak.{timestamp}"
        )

        counter = 1
        while backup.exists():
            backup = TARGET.with_name(
                f"{TARGET.name}.bak.{timestamp}.{counter}"
            )
            counter += 1

        # Preserve the original file before replacement.
        shutil.copy2(TARGET, backup)

        # Atomic replacement on the same filesystem.
        os.replace(temp_path, TARGET)
        temp_path = None

        print("\nConfiguration successfully saved.")
        print(f"Updated: {TARGET}")
        print(f"Backup:  {backup}")

    finally:
        if temp_path and temp_path.exists():
            temp_path.unlink()


def main():
    print("========================================")
    print("       MNEMOSYNE-X MONITOR SETUP")
    print("========================================")

    monitors = detect_monitors()
    configured = configure_monitors(monitors)
    configure_layout(configured)

    content = generate_lua(configured)

    print("\n========== CONFIGURATION PREVIEW ==========\n")
    print(content)

    print("===========================================")
    confirmation = ask("Replace monitors.lua with this configuration? (yes/no)", "no")

    if confirmation.lower() not in ("yes", "y"):
        print("Cancelled. No files were modified.")
        return 2

    save_configuration(content)


if __name__ == "__main__":
    sys.exit(main())
