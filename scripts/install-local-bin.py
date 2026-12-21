
#!/usr/bin/env python3
"""
Mnemosyne-X Local Bin Installer

Copies scripts from the repository's config/local/bin directory
into the user's ~/.local/bin directory.

Safety:
- Repository files are never modified.
- Existing destination files are skipped by default.
- Overwriting requires --overwrite.
- Symlinks and special files are skipped.
- File permissions and timestamps are preserved.
- No destination files are deleted.
"""

from __future__ import annotations

import argparse
import os
import shutil
import stat
import sys
import tempfile

from pathlib import Path


PROJECT_ROOT = Path(__file__).resolve().parent.parent
SOURCE = PROJECT_ROOT / "config" / "local" / "bin"
DESTINATION = Path.home() / ".local" / "bin"


def parse_args():
    parser = argparse.ArgumentParser(
        description="Install Mnemosyne-X local scripts."
    )

    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Preview installation without changing ~/.local/bin.",
    )

    parser.add_argument(
        "--overwrite",
        action="store_true",
        help="Replace existing files in ~/.local/bin.",
    )

    return parser.parse_args()


def discover_files():
    """Find regular files without following symbolic links."""

    files = []
    skipped = []

    for current, directories, filenames in os.walk(
        SOURCE,
        followlinks=False,
    ):
        current_path = Path(current)

        valid_directories = []

        for directory in directories:
            path = current_path / directory

            if path.is_symlink():
                skipped.append(path.relative_to(SOURCE))
            else:
                valid_directories.append(directory)

        directories[:] = valid_directories

        for filename in filenames:
            path = current_path / filename

            if path.is_symlink():
                skipped.append(path.relative_to(SOURCE))
                continue

            try:
                if not stat.S_ISREG(path.stat().st_mode):
                    skipped.append(path.relative_to(SOURCE))
                    continue
            except OSError as error:
                raise RuntimeError(
                    f"Cannot inspect {path}: {error}"
                ) from error

            files.append(path.relative_to(SOURCE))

    return sorted(files), sorted(skipped)


def validate_destination_path(
    destination_file: Path,
    destination_root: Path,
):
    """Reject symlinked parent directories and paths escaping the destination."""

    destination_root = Path(destination_root)
    destination_file = Path(destination_file)

    try:
        relative = destination_file.relative_to(destination_root)
    except ValueError as error:
        raise OSError("Destination escapes permitted directory.") from error

    if ".." in relative.parts:
        raise OSError("Destination contains parent-directory traversal.")

    if destination_root.is_symlink():
        raise OSError(f"Destination root is a symlink: {destination_root}")

    current = destination_root

    for component in relative.parts[:-1]:
        current = current / component

        if current.is_symlink():
            raise OSError(f"Symlink path component rejected: {current}")


def install_file(
    source_file: Path,
    destination_file: Path,
    destination_root: Path | None = None,
):
    """Copy atomically after validating every destination path component."""

    if destination_root is None:
        destination_root = DESTINATION

    validate_destination_path(destination_file, destination_root)
    destination_file.parent.mkdir(parents=True, exist_ok=True)

    fd, temporary_name = tempfile.mkstemp(
        prefix=destination_file.name + ".",
        suffix=".tmp",
        dir=destination_file.parent,
    )

    os.close(fd)
    temporary_file = Path(temporary_name)

    try:
        shutil.copy2(source_file, temporary_file)
        os.replace(temporary_file, destination_file)

    finally:
        if temporary_file.exists():
            temporary_file.unlink()


def main():
    args = parse_args()

    if not SOURCE.is_dir():
        print(f"ERROR: Source directory does not exist: {SOURCE}")
        return 1

    try:
        files, skipped = discover_files()
    except RuntimeError as error:
        print(f"ERROR: {error}")
        return 1

    if not files:
        print(f"ERROR: No installable files found in {SOURCE}")
        return 1

    print("========== MNEMOSYNE-X LOCAL BIN INSTALLER ==========")
    print(f"Source:      {SOURCE}")
    print(f"Destination: {DESTINATION}")
    print(f"Files found: {len(files)}")
    print(f"Symlinks / special files skipped: {len(skipped)}")
    print()

    installed = 0
    existing = 0
    errors = 0

    for relative_path in files:
        source_file = SOURCE / relative_path
        destination_file = DESTINATION / relative_path

        try:
            validate_destination_path(destination_file, DESTINATION)
        except OSError as error:
            print(f"ERROR (unsafe destination): {relative_path}: {error}")
            errors += 1
            continue

        if destination_file.is_symlink():
            print(f"ERROR (destination is symlink): {relative_path}")
            errors += 1
            continue

        if destination_file.exists():
            if destination_file.is_dir():
                print(f"ERROR (directory conflict): {relative_path}")
                errors += 1
                continue

            if not args.overwrite:
                print(f"SKIP (already exists): {relative_path}")
                existing += 1
                continue

        if args.dry_run:
            action = (
                "REPLACE"
                if destination_file.exists()
                else "INSTALL"
            )
            print(f"{action}: {relative_path}")
            installed += 1
            continue

        try:
            install_file(source_file, destination_file)
            print(f"INSTALLED: {relative_path}")
            installed += 1

        except OSError as error:
            print(f"ERROR: {relative_path}: {error}")
            errors += 1

    for relative_path in skipped:
        print(f"SKIPPED (symlink / special): {relative_path}")

    print()
    print("========== SUMMARY ==========")
    print(f"Installed / planned: {installed}")
    print(f"Existing skipped:   {existing}")
    print(f"Errors:             {errors}")

    if args.dry_run:
        print("DRY RUN: No files were installed.")

    if errors:
        print("Installation completed with errors.")
        return 1

    print("Installation operation completed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
