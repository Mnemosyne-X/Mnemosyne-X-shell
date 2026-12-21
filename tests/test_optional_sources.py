"""Optional applications with a missing config source must be skipped,
while required applications must still fail loudly."""

import contextlib
import importlib.util
import io
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch


PROJECT_ROOT = Path(__file__).resolve().parents[1]


def load_module(name, relative_path):
    spec = importlib.util.spec_from_file_location(
        name, PROJECT_ROOT / relative_path
    )
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


DEPLOYER = load_module(
    "optional_config_deployer",
    "installer/engines/config-deployer.py",
)
VALIDATOR = load_module(
    "optional_manifest_validator",
    "installer/validate-manifest.py",
)


MANIFEST_TEMPLATE = """\
version = 1

[defaults]
backup = true
preserve_existing = true
remove_stale = false

[applications.core]
description = "Core"
required = true
packages = []
config_source = "config/core"
config_destination = "~/.config/core"

[applications.extra]
description = "Extra"
required = {extra_required}
packages = []
config_source = "config/extra"
config_destination = "~/.config/extra"
"""


class TestManifestValidatorOptionalSources(unittest.TestCase):

    def make_project(self, *, extra_required):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)

        root = Path(temp.name).resolve()
        (root / "config/core").mkdir(parents=True)

        manifest = root / "installer/applications/manifest.toml"
        manifest.parent.mkdir(parents=True)
        manifest.write_text(
            MANIFEST_TEMPLATE.format(
                extra_required=str(extra_required).lower()
            )
        )

        for name, value in (("ROOT", root), ("MANIFEST", manifest)):
            patcher = patch.object(VALIDATOR, name, value)
            patcher.start()
            self.addCleanup(patcher.stop)

    def test_optional_missing_source_passes(self):
        self.make_project(extra_required=False)

        with contextlib.redirect_stdout(io.StringIO()), \
                contextlib.redirect_stderr(io.StringIO()) as err:
            VALIDATOR.validate()

        self.assertIn("optional configuration source not found", err.getvalue())

    def test_required_missing_source_fails(self):
        self.make_project(extra_required=True)

        with contextlib.redirect_stdout(io.StringIO()), \
                contextlib.redirect_stderr(io.StringIO()):
            with self.assertRaises(SystemExit):
                VALIDATOR.validate()


class TestDeployerOptionalSources(unittest.TestCase):

    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)

        self.root = Path(temp.name).resolve()
        self.backups = self.root / "backups"

        patcher = patch.object(DEPLOYER, "ROOT", self.root)
        patcher.start()
        self.addCleanup(patcher.stop)

        DEPLOYER.TRANSACTION_ACTIONS.clear()
        self.addCleanup(DEPLOYER.TRANSACTION_ACTIONS.clear)

    @staticmethod
    def application(*, required, source="config/extra"):
        return {
            "required": required,
            "config_source": source,
            "config_destination": "~/.config/extra",
        }

    def deploy(self, application):
        return DEPLOYER.deploy_application(
            "extra", application, True, self.backups, {}
        )

    def test_optional_missing_source_is_skipped(self):
        with contextlib.redirect_stdout(io.StringIO()) as out:
            self.deploy(self.application(required=False))

        self.assertIn("skipping", out.getvalue())
        self.assertEqual(DEPLOYER.TRANSACTION_ACTIONS, [])

    def test_required_missing_source_still_fails(self):
        with contextlib.redirect_stdout(io.StringIO()):
            with self.assertRaises(SystemExit):
                self.deploy(self.application(required=True))

    def test_source_escaping_project_root_is_rejected_even_if_optional(self):
        with contextlib.redirect_stdout(io.StringIO()):
            with self.assertRaises(SystemExit):
                self.deploy(
                    self.application(required=False, source="../outside")
                )


if __name__ == "__main__":
    unittest.main()
