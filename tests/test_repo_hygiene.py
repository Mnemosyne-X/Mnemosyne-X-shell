"""Guards against repository mistakes that only show up on someone else's
machine: machine-specific symlinks, scripts without a valid shebang, shell
syntax errors, and a manifest that does not match the files in the repo."""

import contextlib
import importlib.util
import io
import os
import re
import shutil
import subprocess
import unittest
from pathlib import Path


PROJECT_ROOT = Path(__file__).resolve().parents[1]
SKIP_DIRS = {".git", "__pycache__", ".pytest_cache", ".repair-backups"}
BASH_SHEBANG = re.compile(rb"^#!.*\bbash\b")


def repo_files():
    for current, directories, names in os.walk(PROJECT_ROOT):
        directories[:] = [d for d in directories if d not in SKIP_DIRS]

        for name in names:
            yield Path(current) / name


def first_line(path):
    with open(path, "rb") as file:
        return file.readline()


def relative(path):
    return str(path.relative_to(PROJECT_ROOT))


class TestRepositoryHygiene(unittest.TestCase):

    def test_no_broken_or_absolute_symlinks(self):
        problems = []

        for path in repo_files():
            if not path.is_symlink():
                continue

            target = os.readlink(path)

            if os.path.isabs(target) or not path.exists():
                problems.append(f"{relative(path)} -> {target}")

        self.assertEqual(problems, [], "Machine-specific symlinks found.")

    def test_shebangs_are_valid(self):
        """A shebang must be on line 1, and executables must have one."""
        problems = []

        for path in repo_files():
            if path.is_symlink() or not path.is_file():
                continue

            with open(path, "rb") as file:
                head = file.read(512)

            if not head or b"\0" in head or head.startswith(b"#!"):
                continue

            if any(line.startswith(b"#!") for line in head.splitlines()[:3]):
                problems.append(f"{relative(path)}: shebang is not on line 1")
            elif os.access(path, os.X_OK):
                problems.append(
                    f"{relative(path)}: executable but has no shebang"
                )

        self.assertEqual(problems, [], "Invalid shebang usage.")

    @unittest.skipUnless(shutil.which("bash"), "bash is not available")
    def test_bash_scripts_have_valid_syntax(self):
        problems = []

        for path in repo_files():
            if path.is_symlink() or not path.is_file():
                continue

            if not BASH_SHEBANG.match(first_line(path)):
                continue

            result = subprocess.run(
                ["bash", "-n", str(path)],
                capture_output=True,
                text=True,
                check=False,
            )

            if result.returncode != 0:
                problems.append(f"{relative(path)}: {result.stderr.strip()}")

        self.assertEqual(problems, [], "Shell syntax errors found.")

    def test_shipped_manifest_is_valid(self):
        spec = importlib.util.spec_from_file_location(
            "hygiene_manifest_validator",
            PROJECT_ROOT / "installer/validate-manifest.py",
        )
        validator = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(validator)

        with contextlib.redirect_stdout(io.StringIO()), \
                contextlib.redirect_stderr(io.StringIO()):
            validator.validate()


if __name__ == "__main__":
    unittest.main()
