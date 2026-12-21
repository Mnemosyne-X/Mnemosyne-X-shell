#!/usr/bin/env python3

import argparse
import importlib.util
import shutil
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]


def load_engine(name, path):
    spec = importlib.util.spec_from_file_location(name, path)

    if spec is None or spec.loader is None:
        raise RuntimeError(f"Cannot load deployment engine: {path}")

    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def run_transaction():
    config_engine = load_engine(
        "mnemosyne_config_deployer",
        ROOT / "installer/engines/config-deployer.py",
    )

    waybar_engine = load_engine(
        "mnemosyne_waybar_deployer",
        ROOT / "scripts/deploy-waybar.py",
    )

    # Validate all prerequisites before modifying destinations.
    if not shutil.which("waybar"):
        raise RuntimeError("Waybar is not installed or unavailable in PATH.")

    files = waybar_engine.collect_files()
    waybar_engine.validate_source(files)

    print("Waybar source validation passed.")
    print("Starting generic configuration deployment.")

    config_engine.deploy_all(dry_run=False)

    print("Generic deployment completed.")
    print("Starting Waybar deployment without reloading it.")

    try:
        waybar_engine.deploy(files)

    except Exception as error:
        print(
            f"ERROR: Waybar deployment failed: {error}",
            file=sys.stderr,
        )
        print("Rolling back generic configuration deployment.")

        if not config_engine.rollback_deployment():
            raise RuntimeError(
                "CRITICAL: Generic rollback incomplete. "
                "Manual recovery may be required."
            ) from error

        raise RuntimeError(
            "Waybar failed. Generic configuration was rolled back."
        ) from error

    # Both engines succeeded. Discard generic rollback actions.
    config_engine.TRANSACTION_ACTIONS.clear()

    print("Both deployment engines completed successfully.")
    print("Combined deployment transaction committed.")


def main():
    parser = argparse.ArgumentParser(
        description="Coordinate Mnemosyne-X configuration deployment."
    )
    parser.add_argument(
        "--apply",
        action="store_true",
        required=True,
        help="Explicitly authorize deployment.",
    )
    parser.parse_args()

    try:
        run_transaction()
        return 0

    except Exception as error:
        print(f"DEPLOYMENT ERROR: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
