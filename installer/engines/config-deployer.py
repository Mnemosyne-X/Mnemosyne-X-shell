#!/usr/bin/env python3

import argparse
import os
import shutil
import sys
import tempfile
import tomllib
from datetime import datetime
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
MANIFEST = ROOT / "installer/applications/manifest.toml"


TRANSACTION_ACTIONS = []


def rollback_deployment():
    log("WARN", "Deployment failed. Rolling back changes.")
    rollback_failures = []

    for action, target, backup in reversed(TRANSACTION_ACTIONS):
        temporary = None

        try:
            if action == "restore":
                if not backup.is_file():
                    raise OSError(f"Backup missing: {backup}")

                with tempfile.NamedTemporaryFile(
                    dir=target.parent,
                    prefix=".mnemosyne-rollback-",
                    delete=False,
                ) as temp:
                    temporary = Path(temp.name)

                shutil.copy2(backup, temporary)
                os.replace(temporary, target)
                temporary = None

                log("ROLLBACK", f"Restored: {target}")

            elif action == "remove":
                if target.is_symlink():
                    raise OSError(f"Refusing to remove symlink: {target}")

                if target.exists():
                    target.unlink()

                log("ROLLBACK", f"Removed created file: {target}")

        except Exception as error:
            rollback_failures.append((target, error))
            log("ERROR", f"Rollback failed for {target}: {error}")

        finally:
            if temporary and temporary.exists():
                temporary.unlink()

    TRANSACTION_ACTIONS.clear()

    if rollback_failures:
        log("ERROR", f"Rollback incomplete: {len(rollback_failures)} operation(s) failed.")
        return False

    log("OK", "Rollback completed successfully.")
    return True


def log(level, message):
    print(f"[{level}] {message}")


def fail(message):
    log("ERROR", message)
    raise SystemExit(1)


def load_applications():
    try:
        with MANIFEST.open("rb") as file:
            data = tomllib.load(file)
    except (OSError, tomllib.TOMLDecodeError) as error:
        fail(f"Cannot read manifest: {error}")

    applications = data.get("applications")

    if not isinstance(applications, dict):
        fail("Invalid applications section.")

    return applications


def validate_source(source, optional=False):
    """Return the source directory, or None if it is optional and missing."""
    path = (ROOT / source).resolve()

    if not path.is_relative_to(ROOT):
        fail(f"Invalid configuration source: {source}")

    if not path.is_dir():
        if optional:
            return None

        fail(f"Invalid configuration source: {source}")

    return path


def reject_symlink_components(path, boundary):
    path = Path(os.path.abspath(path))
    boundary = Path(os.path.abspath(boundary))

    try:
        relative = path.relative_to(boundary)
    except ValueError:
        fail(f"Path escapes permitted directory: {path}")

    current = boundary

    if current.is_symlink():
        fail(f"Symlink boundary rejected: {current}")

    for component in relative.parts:
        current = current / component

        if current.is_symlink():
            fail(f"Symlink path component rejected: {current}")


def validate_destination(destination):
    if not destination.startswith("~/"):
        fail(f"Invalid destination: {destination}")

    home = Path.home().resolve()
    path = Path(destination).expanduser()

    if not path.is_relative_to(home):
        fail(f"Destination escapes home directory: {destination}")

    reject_symlink_components(path, home)

    return path


def deploy_application(name, application, dry_run, backup_root, defaults):
    # Dedicated deployment scripts are handled separately.
    backup_enabled = defaults.get("backup", True)
    if application.get("deploy_script"):
        log("INFO", f"{name}: delegated to dedicated deployment script.")
        return

    source = validate_source(
        application["config_source"],
        optional=not application.get("required", False),
    )

    if source is None:
        log(
            "WARN",
            f"{name}: optional configuration source not found "
            f"({application['config_source']}); skipping.",
        )
        return

    destination = validate_destination(application["config_destination"])

    files = sorted(source.rglob("*"))

    for source_file in files:
        if source_file.is_symlink():
            fail(f"Source symlink rejected: {source_file}")

        if not source_file.is_file():
            continue

        relative = source_file.relative_to(source)

        if name == "quickshell" and relative == Path("services/ArgusService.qml"):
            log("INFO", "Preserving user-managed ArgusService.qml.")
            continue

        target = destination / relative

        reject_symlink_components(target.parent, Path.home().resolve())

        if target.exists() and target.is_symlink():
            fail(f"Destination symlink rejected: {target}")

        if target.exists() and not target.is_file():
            fail(f"Destination is not a regular file: {target}")

        if dry_run:
            action = "REPLACE" if target.exists() else "CREATE"
            log("DRY-RUN", f"{action}: {target}")
            continue

        target_existed = target.exists()
        target.parent.mkdir(parents=True, exist_ok=True)

        if target_existed and backup_enabled:
            backup = backup_root / name / relative
            backup.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(target, backup)
            TRANSACTION_ACTIONS.append(("restore", target, backup))
            log("BACKUP", str(backup))

        temporary = None

        try:
            with tempfile.NamedTemporaryFile(
                dir=target.parent,
                prefix=".mnemosyne-",
                delete=False,
            ) as temp:
                temporary = Path(temp.name)

            shutil.copy2(source_file, temporary)
            os.replace(temporary, target)
            temporary = None

            if not target_existed:
                TRANSACTION_ACTIONS.append(("remove", target, None))

        finally:
            if temporary and temporary.exists():
                temporary.unlink()

        log("DEPLOYED", str(target))



def deploy_all(dry_run=False):
    applications = load_applications()

    with MANIFEST.open("rb") as manifest_file:
        manifest_data = tomllib.load(manifest_file)

    defaults = manifest_data.get("defaults", {})

    if not isinstance(defaults, dict):
        fail("Invalid manifest defaults section.")

    for policy in ("backup", "preserve_existing", "remove_stale"):
        if policy in defaults and type(defaults[policy]) is not bool:
            fail(f"Invalid manifest policy: {policy} must be boolean.")

    if defaults.get("remove_stale", False):
        fail("Automatic stale-file removal is not supported by this deployer.")

    if not dry_run and defaults.get("backup", True) is not True:
        fail(
            "Unsafe deployment policy: backups must be enabled "
            "for transactional deployment."
        )

    timestamp = datetime.now().strftime("%Y%m%d-%H%M%S")
    backup_root = (
        Path.home()
        / ".local/state/mnemosyne/backups"
        / timestamp
    )

    log("INFO", "Mnemosyne-X configuration deployment")
    log("INFO", f"Mode: {'DRY-RUN' if dry_run else 'APPLY'}")

    TRANSACTION_ACTIONS.clear()

    try:
        for name, application in applications.items():
            log("INFO", f"Processing {name}")
            deploy_application(
                name,
                application,
                dry_run,
                backup_root,
                defaults,
            )

    except BaseException:
        if not dry_run:
            rollback_success = rollback_deployment()

            if not rollback_success:
                log("ERROR", "CRITICAL: Manual recovery may be required.")

        raise

    log("OK", "Configuration deployment completed.")

def main():
    parser = argparse.ArgumentParser(
        description="Mnemosyne-X configuration deployment engine"
    )

    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Show planned changes without modifying destinations",
    )

    parser.add_argument(
        "--apply",
        action="store_true",
        help="Explicitly authorize configuration deployment",
    )

    args = parser.parse_args()

    if args.dry_run and args.apply:
        fail("Choose either --dry-run or --apply.")

    if not args.dry_run and not args.apply:
        fail("Specify --dry-run or --apply explicitly.")

    deploy_all(args.dry_run)



if __name__ == "__main__":
    main()
