#!/usr/bin/env python3

import sys
import tomllib
from pathlib import Path


ROOT = Path(__file__).resolve().parent.parent
MANIFEST = ROOT / "installer/applications/manifest.toml"


def fail(message):
    print(f"[ERROR] {message}", file=sys.stderr)
    raise SystemExit(1)


def validate():
    if not MANIFEST.is_file():
        fail("Application manifest not found.")

    try:
        with MANIFEST.open("rb") as file:
            data = tomllib.load(file)
    except tomllib.TOMLDecodeError as error:
        fail(f"Invalid TOML: {error}")

    if data.get("version") != 1:
        fail("Unsupported or missing manifest version.")

    defaults = data.get("defaults")
    applications = data.get("applications")

    if not isinstance(defaults, dict):
        fail("Missing or invalid [defaults] section.")

    if not isinstance(applications, dict) or not applications:
        fail("No applications defined.")

    required_defaults = {
        "backup": bool,
        "preserve_existing": bool,
        "remove_stale": bool,
    }

    for key, expected_type in required_defaults.items():
        if not isinstance(defaults.get(key), expected_type):
            fail(f"Invalid default: {key}")

    destinations = set()

    for name, app in applications.items():
        if not isinstance(app, dict):
            fail(f"{name}: application definition must be a table.")

        for field in ("description", "required",
                      "packages", "config_source",
                      "config_destination"):
            if field not in app:
                fail(f"{name}: missing field '{field}'.")

        if not isinstance(app["description"], str):
            fail(f"{name}: description must be a string.")

        if not isinstance(app["required"], bool):
            fail(f"{name}: required must be boolean.")

        if not isinstance(app["packages"], list) or not all(
            isinstance(package, str) and package
            for package in app["packages"]
        ):
            fail(f"{name}: packages must be a list of non-empty strings.")

        source = app["config_source"]

        if not isinstance(source, str) or not source:
            fail(f"{name}: invalid config_source.")

        source_path = (ROOT / source).resolve()

        if not source_path.is_relative_to(ROOT):
            fail(f"{name}: config_source escapes project root.")

        if not source_path.is_dir():
            if app["required"]:
                fail(
                    f"{name}: required configuration source does not "
                    f"exist: {source}"
                )

            print(
                f"[WARN] {name}: optional configuration source not found: "
                f"{source} (will be skipped)",
                file=sys.stderr,
            )

        destination = app["config_destination"]

        if not isinstance(destination, str) or not destination.startswith("~/"):
            fail(f"{name}: destination must start with ~/.")

        if destination in destinations:
            fail(f"{name}: duplicate destination: {destination}")

        destinations.add(destination)

        deploy_script = app.get("deploy_script")

        if deploy_script is not None:
            if not isinstance(deploy_script, str):
                fail(f"{name}: deploy_script must be a string.")

            script_path = (ROOT / deploy_script).resolve()

            if not script_path.is_relative_to(ROOT):
                fail(f"{name}: deploy_script escapes project root.")

            if not script_path.is_file():
                fail(f"{name}: deployment script not found: {deploy_script}")

        print(f"[ OK ] {name}")

    print()
    print(f"[ OK ] Validated {len(applications)} applications.")
    print("[ OK ] Manifest validation passed.")


if __name__ == "__main__":
    validate()
