#!/usr/bin/env python3

"""
Mnemosyne-X temperature configurator.

Detects a suitable CPU temperature sensor and updates only
the sensor-selection properties in the existing Waybar module.
"""

import json
import os
import re
import shutil
import sys
import tempfile

from datetime import datetime
from pathlib import Path


ROOT = Path(__file__).resolve().parent.parent
TARGET = ROOT / "config/waybar/sidebar/config.jsonc"

HWMON = Path("/sys/class/hwmon")
THERMAL = Path("/sys/class/thermal")

CPU_DRIVERS = {
    "k10temp": 100,
    "coretemp": 100,
    "zenpower": 100,
    "cpu_thermal": 95,
    "cpu-thermal": 95,
    "cpu_temp": 90,
    "soc_thermal": 85,
    "soc-thermal": 85,
}

CPU_LABELS = {
    "package id 0": 40,
    "package": 35,
    "tctl": 35,
    "tdie": 35,
    "cpu": 30,
}

SENSOR_KEYS = {
    "hwmon-name",
    "hwmon-by-name",
    "hwmon-path",
    "hwmon-path-abs",
    "input-filename",
    "thermal-zone",
}


def read_file(path):
    try:
        return path.read_text().strip()
    except (OSError, UnicodeError):
        return ""


def valid_temperature(raw):
    try:
        value = int(raw) / 1000
    except (ValueError, TypeError):
        return None

    if -40 <= value <= 150:
        return value

    return None


def discover_hwmon():
    devices = []

    for device in HWMON.glob("hwmon*"):
        name = read_file(device / "name").lower()

        if not name:
            continue

        devices.append((device, name))

    name_counts = {}

    for _, name in devices:
        name_counts[name] = name_counts.get(name, 0) + 1

    candidates = []

    for device, name in devices:
        driver_score = CPU_DRIVERS.get(name, 0)

        for input_file in sorted(device.glob("temp*_input")):
            temperature = valid_temperature(read_file(input_file))

            if temperature is None:
                continue

            label_name = input_file.name.removesuffix("_input") + "_label"
            label = read_file(device / label_name).lower()

            label_score = max(
                (
                    score
                    for known, score in CPU_LABELS.items()
                    if known in label
                ),
                default=0,
            )

            # Known CPU drivers are preferred.
            # Unknown drivers require a strong CPU-specific label.
            if not driver_score and label_score < 30:
                continue

            score = driver_score + label_score

            # Prefer Tctl over Tdie when scores otherwise tie.
            if label == "tctl":
                score += 3

            candidates.append({
                "kind": "hwmon",
                "score": score,
                "name": name,
                "input": input_file.name,
                "label": label,
                "temperature": temperature,
                "path": str(device.resolve().parent),
                "unique_name": name_counts[name] == 1,
            })

    candidates.sort(
        key=lambda item: (
            -item["score"],
            item["name"],
            item["input"],
        )
    )

    return candidates


def discover_thermal_zone():
    candidates = []

    priorities = {
        "cpu": 50,
        "package": 45,
        "soc": 40,
        "x86_pkg_temp": 50,
        "acpitz": 10,
    }

    for zone in THERMAL.glob("thermal_zone*"):
        zone_type = read_file(zone / "type").lower()
        temperature = valid_temperature(read_file(zone / "temp"))

        if temperature is None:
            continue

        score = max(
            (
                value
                for label, value in priorities.items()
                if label in zone_type
            ),
            default=0,
        )

        if score == 0:
            continue

        try:
            index = int(zone.name.removeprefix("thermal_zone"))
        except ValueError:
            continue

        candidates.append({
            "kind": "thermal",
            "score": score,
            "type": zone_type,
            "index": index,
            "temperature": temperature,
        })

    candidates.sort(
        key=lambda item: (-item["score"], item["index"])
    )

    return candidates


def find_temperature_block(content):
    def skip_trivia(position):
        while position < len(content):
            if content[position].isspace():
                position += 1
                continue

            if content.startswith("//", position):
                newline = content.find("\n", position + 2)
                position = len(content) if newline == -1 else newline + 1
                continue

            if content.startswith("/*", position):
                close = content.find("*/", position + 2)
                if close == -1:
                    raise RuntimeError("Unterminated JSONC block comment.")
                position = close + 2
                continue

            break

        return position

    def string_end(position):
        position += 1
        escaped = False

        while position < len(content):
            char = content[position]

            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == '"':
                return position + 1

            position += 1

        raise RuntimeError("Unterminated JSON string.")

    def matching_brace(opening):
        depth = 0
        position = opening

        while position < len(content):
            char = content[position]

            if content.startswith("//", position):
                newline = content.find("\n", position + 2)
                position = len(content) if newline == -1 else newline + 1
                continue

            if content.startswith("/*", position):
                close = content.find("*/", position + 2)
                if close == -1:
                    raise RuntimeError("Unterminated JSONC block comment.")
                position = close + 2
                continue

            if char == '"':
                position = string_end(position)
                continue

            if char == "{":
                depth += 1
            elif char == "}":
                depth -= 1

                if depth == 0:
                    return position + 1

            position += 1

        raise RuntimeError("Could not find the end of the temperature module.")

    position = skip_trivia(0)

    if position >= len(content) or content[position] != "{":
        raise RuntimeError("Configuration root must be a JSON object.")

    root_opening = position
    depth = 1
    position += 1
    matches = []

    while position < len(content):
        position = skip_trivia(position)

        if position >= len(content):
            break

        char = content[position]

        if char == '"':
            key_end = string_end(position)
            token = content[position:key_end]

            try:
                key = json.loads(token)
            except json.JSONDecodeError:
                raise RuntimeError("Invalid JSON property name.")

            value_position = skip_trivia(key_end)

            if (
                depth == 1
                and value_position < len(content)
                and content[value_position] == ":"
            ):
                value_position = skip_trivia(value_position + 1)

                if (
                    key == "temperature"
                    and value_position < len(content)
                    and content[value_position] == "{"
                ):
                    matches.append(value_position)

            position = key_end
            continue

        if char == "{":
            depth += 1
        elif char == "}":
            depth -= 1

            if depth == 0:
                break

        position += 1

    if not matches:
        raise RuntimeError(
            'Could not find the top-level sidebar "temperature" module.'
        )

    if len(matches) > 1:
        raise RuntimeError(
            'Found multiple top-level "temperature" modules; '
            "refusing to modify an ambiguous configuration."
        )

    opening = matches[0]
    ending = matching_brace(opening)

    line_start = content.rfind("\n", 0, opening) + 1
    indent_match = re.match(r"([ \t]*)", content[line_start:])

    return indent_match, opening, ending

def build_sensor_properties(sensor, child):
    if sensor["kind"] == "hwmon":
        if sensor["unique_name"]:
            properties = [
                ("hwmon-name", json.dumps(sensor["name"])),
            ]
        else:
            properties = [
                ("hwmon-path-abs", json.dumps(sensor["path"])),
            ]

        properties.append(
            ("input-filename", json.dumps(sensor["input"]))
        )

    else:
        properties = [
            ("thermal-zone", str(sensor["index"])),
        ]

    return "".join(
        f'{child}"{key}": {value},\n'
        for key, value in properties
    )


def replace_sensor_properties(block, indent, sensor):
    child = indent + "  "

    selector_pattern = re.compile(
        r'(?m)^[ \t]*"('
        + "|".join(re.escape(key) for key in SENSOR_KEYS)
        + r')"\s*:\s*[^,\n]*(?:,)?[ \t]*\n'
    )

    body = selector_pattern.sub("", block[1:-1]).strip()
    properties = build_sensor_properties(sensor, child)

    return (
        "{\n"
        + properties
        + body
        + "\n"
        + indent
        + "}"
    )


def remove_jsonc_comments(content):
    result = []
    index = 0
    in_string = False
    escaped = False

    while index < len(content):
        char = content[index]
        next_char = content[index + 1:index + 2]

        if in_string:
            result.append(char)

            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == '"':
                in_string = False

            index += 1
            continue

        if char == '"':
            in_string = True
            result.append(char)
            index += 1
            continue

        if char == "/" and next_char == "/":
            while index < len(content) and content[index] != "\n":
                index += 1
            continue

        if char == "/" and next_char == "*":
            index += 2

            while index < len(content):
                if content[index:index + 2] == "*/":
                    index += 2
                    break
                index += 1

            continue

        result.append(char)
        index += 1

    return "".join(result)


def strip_jsonc_trailing_commas(content):
    result = []
    index = 0
    in_string = False
    escaped = False

    while index < len(content):
        char = content[index]

        if in_string:
            result.append(char)

            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == '"':
                in_string = False

            index += 1
            continue

        if char == '"':
            in_string = True
            result.append(char)
            index += 1
            continue

        if char == ",":
            lookahead = index + 1

            while lookahead < len(content) and content[lookahead].isspace():
                lookahead += 1

            if lookahead < len(content) and content[lookahead] in "}]":
                index += 1
                continue

        result.append(char)
        index += 1

    return "".join(result)


def validate_jsonc(content):
    cleaned = remove_jsonc_comments(content)
    cleaned = strip_jsonc_trailing_commas(cleaned)

    json.loads(cleaned)


def save_configuration(content):
    original = TARGET.read_bytes()
    mode = TARGET.stat().st_mode & 0o7777

    timestamp = datetime.now().strftime(
        "%Y%m%d-%H%M%S-%f"
    )

    backup = TARGET.with_name(
        TARGET.name + ".bak." + timestamp
    )

    while backup.exists():
        backup = TARGET.with_name(backup.name + ".1")

    fd, temporary = tempfile.mkstemp(
        prefix=TARGET.name + ".",
        dir=TARGET.parent,
    )

    replaced = False

    try:
        file = os.fdopen(fd, "w")
        fd = None

        with file:
            file.write(content)
            file.flush()
            os.fsync(file.fileno())

        os.chmod(temporary, mode)

        # Preserve and verify the original before replacement.
        shutil.copy2(TARGET, backup)

        if backup.read_bytes() != original:
            raise RuntimeError(
                "Backup verification failed; original was not replaced."
            )

        os.replace(temporary, TARGET)
        replaced = True

        # Synchronise the directory entry for crash durability.
        directory_fd = os.open(
            TARGET.parent,
            os.O_RDONLY | getattr(os, "O_DIRECTORY", 0),
        )

        try:
            os.fsync(directory_fd)
        finally:
            os.close(directory_fd)

    finally:
        if fd is not None:
            os.close(fd)

        if os.path.exists(temporary):
            os.unlink(temporary)

        if not replaced and backup.exists():
            backup.unlink()

    return backup


def main():
    if not TARGET.is_file():
        print(f"ERROR: Configuration not found: {TARGET}")
        return 1

    try:
        original = TARGET.read_text()

        # Validate the existing file before attempting modification.
        validate_jsonc(original)

        match, start, end = find_temperature_block(original)

        sensors = discover_hwmon()

        if sensors:
            selected = sensors[0]

            print(
                f"Selected CPU sensor: {selected['name']} "
                f"({selected['label'] or selected['input']})"
            )

        else:
            zones = discover_thermal_zone()

            if not zones:
                raise RuntimeError(
                    "No suitable CPU temperature sensor found."
                )

            selected = zones[0]

            print(
                f"Selected thermal zone: {selected['type']}"
            )

        print(
            f"Current reading: {selected['temperature']:.1f}°C"
        )

        indent = match.group(1)

        old_block = original[start:end]

        new_block = replace_sensor_properties(
            old_block,
            indent,
            selected,
        )

        updated = (
            original[:start]
            + new_block
            + original[end:]
        )

        validate_jsonc(updated)

        if updated == original:
            print("Configuration is already up to date.")
            return 0

        backup = save_configuration(updated)

        print()
        print("Temperature configuration updated.")
        print(f"Target: {TARGET}")
        print(f"Backup: {backup}")

        return 0

    except (OSError, ValueError, RuntimeError, json.JSONDecodeError) as error:
        print(f"ERROR: {error}")
        print("Original configuration has not been intentionally modified.")
        return 1


if __name__ == "__main__":
    sys.exit(main())
