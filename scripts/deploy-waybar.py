
#!/usr/bin/env python3
"""
Mnemosyne-X — Waybar deployment

Deploys the repository's Waybar configuration into ~/.config/waybar.

Features:
- Explicit deployment scope.
- JSONC validation.
- CSS import validation.
- Waybar include validation.
- Script-reference validation.
- Bash syntax validation.
- Backups before overwriting files.
- Preservation of unrelated user files.
- Managed-file manifest for future upgrades.
- Rollback if deployment fails.
- Reloads running Waybar instances after successful deployment.
"""

from __future__ import annotations

import argparse
import fnmatch
import hashlib
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile

from datetime import datetime
from pathlib import Path


# ---------------------------------------------------------
# PATHS
# ---------------------------------------------------------

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "config" / "waybar"

DESTINATION = Path.home() / ".config" / "waybar"

STATE = Path.home() / ".local" / "state" / "mnemosyne" / "waybar"
MANIFEST = STATE / "managed-files.json"


# ---------------------------------------------------------
# DEPLOYMENT SCOPE
# ---------------------------------------------------------

FIXED_FILES = (
    "config.jsonc",
    "style.css",
    "sidebar/config.jsonc",
    "sidebar/style.css",
    "sidebar/colors.css",
)

DIRECTORIES = (
    "modules",
    "scripts",
    "styles",
)


class DeployError(Exception):
    pass


# ---------------------------------------------------------
# GENERAL UTILITIES
# ---------------------------------------------------------

def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def relative_path(path: Path) -> str:
    return path.relative_to(SOURCE).as_posix()


def safe_relative_path(value: str) -> Path:
    path = Path(value)

    if path.is_absolute() or ".." in path.parts:
        raise DeployError(f"Unsafe manifest path: {value}")

    return path


def atomic_write(path: Path, data: bytes, mode: int = 0o644) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)

    fd, temporary = tempfile.mkstemp(
        prefix=path.name + ".",
        dir=path.parent,
    )

    try:
        with os.fdopen(fd, "wb") as file:
            file.write(data)
            file.flush()
            os.fsync(file.fileno())

        os.chmod(temporary, mode)
        os.replace(temporary, path)

    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)


def check_safe_destination(path: Path) -> None:
    """
    Reject symlinks in the destination path to avoid
    accidentally writing outside the intended directory.
    """

    current = DESTINATION

    if current.is_symlink():
        raise DeployError(
            f"Destination is a symlink: {current}"
        )

    relative = path.relative_to(DESTINATION)

    for part in relative.parts[:-1]:
        current = current / part

        if current.is_symlink():
            raise DeployError(
                f"Destination directory is a symlink: {current}"
            )

    if path.is_symlink():
        raise DeployError(
            f"Destination file is a symlink: {path}"
        )


# ---------------------------------------------------------
# JSONC PARSING
# ---------------------------------------------------------

def remove_jsonc_comments(content: str) -> str:
    result = []

    index = 0
    in_string = False
    escaped = False
    in_line_comment = False
    in_block_comment = False

    while index < len(content):
        char = content[index]
        next_char = content[index + 1:index + 2]

        if in_line_comment:
            if char == "\n":
                in_line_comment = False
                result.append(char)
            else:
                result.append(" ")

            index += 1
            continue

        if in_block_comment:
            if char == "*" and next_char == "/":
                result.extend((" ", " "))
                in_block_comment = False
                index += 2
            else:
                result.append("\n" if char == "\n" else " ")
                index += 1

            continue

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
            in_line_comment = True
            result.extend((" ", " "))
            index += 2
            continue

        if char == "/" and next_char == "*":
            in_block_comment = True
            result.extend((" ", " "))
            index += 2
            continue

        result.append(char)
        index += 1

    if in_block_comment:
        raise DeployError("Unterminated JSONC block comment.")

    return "".join(result)


def remove_trailing_commas(content: str) -> str:
    result = []

    in_string = False
    escaped = False
    index = 0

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

            while (
                lookahead < len(content)
                and content[lookahead].isspace()
            ):
                lookahead += 1

            if (
                lookahead < len(content)
                and content[lookahead] in "}]"
            ):
                index += 1
                continue

        result.append(char)
        index += 1

    return "".join(result)


def validate_jsonc(path: Path) -> None:
    try:
        content = path.read_text(encoding="utf-8")

        cleaned = remove_jsonc_comments(content)
        cleaned = remove_trailing_commas(cleaned)

        json.loads(cleaned)

    except (OSError, UnicodeError, json.JSONDecodeError) as exc:
        raise DeployError(
            f"Invalid JSONC: {path}\n{exc}"
        ) from exc


# ---------------------------------------------------------
# SOURCE FILE DISCOVERY
# ---------------------------------------------------------

def collect_files() -> list[Path]:
    if not SOURCE.is_dir():
        raise DeployError(
            f"Waybar source directory not found: {SOURCE}"
        )

    files = []

    for name in FIXED_FILES:
        path = SOURCE / name

        if not path.is_file():
            raise DeployError(
                f"Required file missing: {path}"
            )

        files.append(path)

    for directory in DIRECTORIES:
        root = SOURCE / directory

        if not root.is_dir():
            raise DeployError(
                f"Required directory missing: {root}"
            )

        for path in sorted(root.rglob("*")):
            if path.is_symlink():
                raise DeployError(
                    f"Symlinks are not supported: {path}"
                )

            if not path.is_file():
                continue

            if path.name.endswith(".disabled"):
                continue

            if ".bak." in path.name:
                continue

            if directory == "modules":
                if path.suffix not in (".jsonc", ".json"):
                    continue

            elif directory == "styles":
                if path.suffix != ".css":
                    continue

            elif directory == "scripts":
                # Only deploy regular files inside scripts/.
                pass

            files.append(path)

    # Check for duplicate entries.
    unique = {
        relative_path(path): path
        for path in files
    }

    return [
        unique[name]
        for name in sorted(unique)
    ]


# ---------------------------------------------------------
# CONFIGURATION VALIDATION
# ---------------------------------------------------------

def strip_css_comments(content: str) -> str:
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
            elif char in ("'", '"'):
                in_string = False

            index += 1
            continue

        if char in ("'", '"'):
            in_string = True
            result.append(char)
            index += 1
            continue

        if char == "/" and next_char == "*":
            end = content.find("*/", index + 2)

            if end == -1:
                raise DeployError(
                    "Unterminated CSS block comment."
                )

            result.append("\n")
            index = end + 2
            continue

        result.append(char)
        index += 1

    return "".join(result)


def validate_css_imports(files: list[Path]) -> None:
    pattern = re.compile(
        r"""@import\s+(?:url\(\s*)?["']([^"']+)["']\s*\)?\s*;"""
    )

    for path in files:
        if path.suffix != ".css":
            continue

        content = strip_css_comments(
            path.read_text(encoding="utf-8")
        )

        for imported in pattern.findall(content):
            if imported.startswith(("http://", "https://", "data:")):
                continue

            imported_path = (path.parent / imported).resolve()

            try:
                imported_path.relative_to(SOURCE.resolve())
            except ValueError:
                raise DeployError(
                    f"CSS import escapes Waybar source: "
                    f"{path}: {imported}"
                )

            if not imported_path.is_file():
                raise DeployError(
                    f"Missing CSS import in {path}: {imported}"
                )


def validate_waybar_includes() -> None:
    config = SOURCE / "config.jsonc"

    content = config.read_text(encoding="utf-8")
    cleaned = remove_trailing_commas(
        remove_jsonc_comments(content)
    )

    data = json.loads(cleaned)

    includes = data.get("include", [])

    if isinstance(includes, str):
        includes = [includes]

    if not isinstance(includes, list):
        raise DeployError(
            "Waybar 'include' must be a string or list."
        )

    for pattern in includes:
        if not isinstance(pattern, str):
            raise DeployError(
                "Waybar include entries must be strings."
            )

        if not pattern.startswith("~/.config/waybar/"):
            raise DeployError(
                f"Unsupported Waybar include path: {pattern}"
            )

        relative = pattern.removeprefix(
            "~/.config/waybar/"
        )

        matches = [
            path for path in SOURCE.glob(relative)
            if path.is_file()
        ]

        if not matches:
            raise DeployError(
                f"Waybar include matches no files: {pattern}"
            )


def validate_script_references(files: list[Path]) -> None:
    pattern = re.compile(
        r"""~/.config/waybar/(scripts/[A-Za-z0-9_./-]+)"""
    )

    for path in files:
        if path.suffix not in (".json", ".jsonc"):
            continue

        content = path.read_text(encoding="utf-8")

        for reference in pattern.findall(content):
            target = SOURCE / reference

            if not target.is_file():
                raise DeployError(
                    f"Missing script referenced by {path}: "
                    f"{reference}"
                )

            if not os.access(target, os.X_OK):
                raise DeployError(
                    f"Referenced script is not executable: "
                    f"{target}"
                )


def validate_bash_scripts(files: list[Path]) -> None:
    bash = shutil.which("bash")

    if not bash:
        raise DeployError(
            "Bash is required to validate Waybar scripts."
        )

    for path in files:
        if "scripts/" not in relative_path(path):
            continue

        result = subprocess.run(
            [bash, "-n", str(path)],
            capture_output=True,
            text=True,
        )

        if result.returncode != 0:
            raise DeployError(
                f"Bash syntax error in {path}:\n"
                f"{result.stderr.strip()}"
            )


def validate_source(files: list[Path]) -> None:
    for path in files:
        if path.suffix in (".json", ".jsonc"):
            validate_jsonc(path)

    validate_waybar_includes()
    validate_css_imports(files)
    validate_script_references(files)
    validate_bash_scripts(files)


# ---------------------------------------------------------
# MANIFEST
# ---------------------------------------------------------

def load_manifest() -> dict[str, str]:
    if not MANIFEST.exists():
        return {}

    try:
        data = json.loads(
            MANIFEST.read_text(encoding="utf-8")
        )

        if not isinstance(data, dict):
            raise ValueError("Manifest must be an object.")

        result = {}

        for name, digest in data.items():
            safe_relative_path(name)

            if (
                not isinstance(digest, str)
                or not re.fullmatch(r"[a-f0-9]{64}", digest)
            ):
                raise ValueError(
                    f"Invalid hash for {name}"
                )

            result[name] = digest

        return result

    except (OSError, UnicodeError, ValueError, json.JSONDecodeError) as exc:
        raise DeployError(
            f"Could not read deployment manifest: {exc}"
        ) from exc


# ---------------------------------------------------------
# BACKUP AND ROLLBACK
# ---------------------------------------------------------

def snapshot_file(path: Path):
    if not path.exists():
        return None

    if not path.is_file():
        raise DeployError(
            f"Expected a regular file: {path}"
        )

    return (
        path.read_bytes(),
        path.stat().st_mode & 0o7777,
    )


def restore_snapshot(path: Path, snapshot) -> None:
    if snapshot is None:
        if path.exists():
            path.unlink()
        return

    data, mode = snapshot
    atomic_write(path, data, mode)


def create_backup(
    backup_root: Path,
    relative: str,
    path: Path,
) -> None:
    if not path.exists():
        return

    backup = backup_root / relative
    backup.parent.mkdir(parents=True, exist_ok=True)

    shutil.copy2(path, backup)


# ---------------------------------------------------------
# DEPLOYMENT
# ---------------------------------------------------------

def deploy(files: list[Path]) -> None:
    previous_manifest = load_manifest()

    new_manifest = {
        relative_path(path): sha256(path.read_bytes())
        for path in files
    }

    current_names = set(new_manifest)
    previous_names = set(previous_manifest)

    stale_names = previous_names - current_names

    # Remove stale files only if they still match the
    # version previously deployed by Mnemosyne-X.
    removable_stale = []

    for name in stale_names:
        relative = safe_relative_path(name)
        target = DESTINATION / relative

        check_safe_destination(target)

        if not target.exists():
            continue

        if not target.is_file():
            raise DeployError(
                f"Managed path is not a regular file: {target}"
            )

        if sha256(target.read_bytes()) == previous_manifest[name]:
            removable_stale.append(name)

    touched_names = set(current_names) | set(removable_stale)

    snapshots = {}
    manifest_snapshot = snapshot_file(MANIFEST)

    for name in touched_names:
        target = DESTINATION / safe_relative_path(name)
        check_safe_destination(target)
        snapshots[name] = snapshot_file(target)

    timestamp = datetime.now().strftime(
        "%Y%m%d-%H%M%S-%f"
    )

    backup_root = STATE / "backups" / timestamp

    STATE.mkdir(parents=True, exist_ok=True)

    # Preserve existing files before making changes.
    try:
        for name in touched_names:
            target = DESTINATION / safe_relative_path(name)

            create_backup(
                backup_root,
                name,
                target,
            )

        if manifest_snapshot is not None:
            create_backup(
                backup_root,
                "_state/managed-files.json",
                MANIFEST,
            )

    except OSError as exc:
        raise DeployError(
            f"Backup creation failed: {exc}"
        ) from exc

    try:
        DESTINATION.mkdir(parents=True, exist_ok=True)

        # Deploy current files.
        for source in files:
            name = relative_path(source)
            target = DESTINATION / safe_relative_path(name)

            check_safe_destination(target)

            data = source.read_bytes()
            mode = source.stat().st_mode & 0o7777

            if (
                target.is_file()
                and target.read_bytes() == data
                and (target.stat().st_mode & 0o7777) == mode
            ):
                continue

            atomic_write(target, data, mode)

        # Remove only unchanged files previously managed.
        for name in removable_stale:
            target = DESTINATION / safe_relative_path(name)

            if target.exists():
                target.unlink()

        # Save the new manifest last.
        manifest_data = json.dumps(
            new_manifest,
            indent=4,
            sort_keys=True,
        ).encode("utf-8") + b"\n"

        atomic_write(MANIFEST, manifest_data)

    except Exception as exc:
        rollback_errors = []

        for name, snapshot in snapshots.items():
            try:
                target = DESTINATION / safe_relative_path(name)
                restore_snapshot(target, snapshot)
            except Exception as rollback_exc:
                rollback_errors.append(
                    f"{name}: {rollback_exc}"
                )

        try:
            restore_snapshot(MANIFEST, manifest_snapshot)
        except Exception as rollback_exc:
            rollback_errors.append(
                f"manifest: {rollback_exc}"
            )

        message = f"Deployment failed: {exc}"

        if rollback_errors:
            message += (
                "\nRollback encountered errors:\n"
                + "\n".join(rollback_errors)
            )
        else:
            message += "\nPrevious files were restored."

        raise DeployError(message) from exc

    print(f"Deployment successful: {len(files)} files.")
    print(f"Backup location: {backup_root}")
    print(f"Manifest: {MANIFEST}")


# ---------------------------------------------------------
# WAYBAR RELOAD
# ---------------------------------------------------------

def reload_waybar() -> None:
    pgrep = shutil.which("pgrep")

    if not pgrep:
        print("Waybar reload skipped: pgrep not found.")
        return

    result = subprocess.run(
        [pgrep, "-x", "waybar"],
        capture_output=True,
        text=True,
    )

    if result.returncode == 1:
        print("No running Waybar instances found.")
        return

    if result.returncode != 0:
        print("Warning: could not inspect Waybar processes.")
        return

    pids = result.stdout.split()

    reloaded = 0

    for pid in pids:
        try:
            os.kill(int(pid), signal.SIGUSR2)
            reloaded += 1
        except (ProcessLookupError, PermissionError, ValueError):
            continue

    print(f"Reload signal sent to {reloaded} Waybar instance(s).")


# ---------------------------------------------------------
# MAIN
# ---------------------------------------------------------

def main() -> int:
    parser = argparse.ArgumentParser(
        description="Deploy Mnemosyne-X Waybar configuration."
    )

    parser.add_argument(
        "--check",
        action="store_true",
        help="Validate source files without deploying.",
    )

    parser.add_argument(
        "--no-reload",
        action="store_true",
        help="Do not reload running Waybar instances.",
    )

    args = parser.parse_args()

    try:
        files = collect_files()

        print(f"Found {len(files)} deployment files.")

        validate_source(files)

        print("All source validation checks passed.")

        if args.check:
            print("Check complete. Nothing was deployed.")
            return 0

        if not shutil.which("waybar"):
            raise DeployError(
                "Waybar is not installed or not available in PATH."
            )

        deploy(files)

        if not args.no_reload:
            reload_waybar()

        return 0

    except DeployError as exc:
        print(f"\nERROR: {exc}", file=sys.stderr)
        return 1

    except OSError as exc:
        print(
            f"\nSYSTEM ERROR: {exc}",
            file=sys.stderr,
        )
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
