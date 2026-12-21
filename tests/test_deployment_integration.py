import importlib.util
import os
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

PROJECT = Path(__file__).resolve().parents[1]


def load_module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Cannot load {path}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class DeploymentIntegrationTests(unittest.TestCase):

    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)

        base = Path(temporary.name)
        self.home = base / "home"
        self.root = base / "project"
        self.home.mkdir()
        self.root.mkdir()

        source = self.root / "config/demo"
        source.mkdir(parents=True)
        (source / "existing.conf").write_text("new generic\n")
        (source / "new.conf").write_text("new file\n")

        manifest = self.root / "installer/applications/manifest.toml"
        manifest.parent.mkdir(parents=True)
        manifest.write_text(
            '[defaults]\n'
            'backup = true\n'
            'preserve_existing = true\n'
            'remove_stale = false\n\n'
            '[applications.demo]\n'
            'description = "Integration test"\n'
            'required = true\n'
            'packages = []\n'
            'config_source = "config/demo"\n'
            'config_destination = "~/.config/demo"\n'
        )

        self.waybar_source = self.root / "config/waybar"
        self.waybar_source.mkdir(parents=True)

        for name, content in {
            "config.jsonc": "{}\n",
            "style.css": "/* test */\n",
            "sidebar/config.jsonc": "{}\n",
            "sidebar/style.css": "/* test */\n",
            "sidebar/colors.css": "/* test */\n",
        }.items():
            target = self.waybar_source / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(content)

        for name in ("modules", "scripts", "styles"):
            (self.waybar_source / name).mkdir(parents=True)

        self.config_dest = self.home / ".config/demo"
        self.config_dest.mkdir(parents=True)
        (self.config_dest / "existing.conf").write_text("old generic\n")

        self.waybar_dest = self.home / ".config/waybar"
        self.waybar_dest.mkdir(parents=True)
        (self.waybar_dest / "config.jsonc").write_text('{"old":true}\n')
        (self.waybar_dest / "unmanaged.txt").write_text("preserve me\n")

        self.config = load_module(
            "integration_config",
            PROJECT / "installer/engines/config-deployer.py",
        )
        self.waybar = load_module(
            "integration_waybar",
            PROJECT / "scripts/deploy-waybar.py",
        )
        self.coordinator = load_module(
            "integration_coordinator",
            PROJECT / "installer/engines/deployment-coordinator.py",
        )

        self.config.ROOT = self.root
        self.config.MANIFEST = manifest

        self.waybar.ROOT = self.root
        self.waybar.SOURCE = self.waybar_source
        self.waybar.DESTINATION = self.waybar_dest
        self.waybar.STATE = self.home / ".local/state/mnemosyne/waybar"
        self.waybar.MANIFEST = self.waybar.STATE / "managed-files.json"

        self.loader_patch = patch.object(
            self.coordinator,
            "load_engine",
            side_effect=lambda name, path: (
                self.config
                if name == "mnemosyne_config_deployer"
                else self.waybar
            ),
        )
        self.loader_patch.start()
        self.addCleanup(self.loader_patch.stop)

        self.which_patch = patch.object(
            self.coordinator.shutil,
            "which",
            return_value="/usr/bin/waybar",
        )
        self.which_patch.start()
        self.addCleanup(self.which_patch.stop)

        self.home_env_patch = patch.dict(
            os.environ, {"HOME": str(self.home)}
        )
        self.home_env_patch.start()
        self.addCleanup(self.home_env_patch.stop)

        self.home_patch = patch.object(
            Path, "home", return_value=self.home
        )
        self.home_patch.start()
        self.addCleanup(self.home_patch.stop)

    def run_transaction(self):
        self.coordinator.run_transaction()

    def test_real_engines_commit_successfully(self):
        self.run_transaction()

        self.assertEqual(
            (self.config_dest / "existing.conf").read_text(),
            "new generic\n",
        )
        self.assertEqual(
            (self.config_dest / "new.conf").read_text(),
            "new file\n",
        )
        self.assertEqual(
            (self.waybar_dest / "config.jsonc").read_text(),
            "{}\n",
        )
        self.assertEqual(
            (self.waybar_dest / "unmanaged.txt").read_text(),
            "preserve me\n",
        )
        self.assertTrue(self.waybar.MANIFEST.is_file())
        self.assertEqual(self.config.TRANSACTION_ACTIONS, [])

        # Verify generic deployment retained the original file.
        generic_backups = list(
            (self.home / ".local/state/mnemosyne/backups").rglob(
                "existing.conf"
            )
        )
        self.assertTrue(generic_backups, "Generic backup was not created.")
        self.assertEqual(
            generic_backups[0].read_text(),
            "old generic\n",
        )

        # Verify Waybar retained the original deployed file.
        waybar_backups = list(
            (self.waybar.STATE / "backups").rglob("config.jsonc")
        )
        self.assertTrue(waybar_backups, "Waybar backup was not created.")
        self.assertEqual(
            waybar_backups[0].read_text(),
            '{"old":true}\n',
        )

    def test_backup_disabled_policy_is_rejected(self):
        manifest = self.config.MANIFEST
        original = manifest.read_text()
        manifest.write_text(original.replace(
            "backup = true",
            "backup = false",
            1,
        ))

        try:
            with self.assertRaises(SystemExit):
                self.config.deploy_all(dry_run=False)
        finally:
            manifest.write_text(original)

        self.assertEqual(
            (self.config_dest / "existing.conf").read_text(),
            "old generic\n",
        )
        self.assertFalse((self.config_dest / "new.conf").exists())

    def test_waybar_failure_rolls_back_both_engines(self):
        real_write = self.waybar.atomic_write
        count = 0

        def injected_write(path, data, mode=0o644):
            nonlocal count
            count += 1
            if count == 2:
                raise OSError("injected write failure")
            return real_write(path, data, mode)

        with patch.object(
            self.waybar, "atomic_write", side_effect=injected_write
        ):
            with self.assertRaisesRegex(
                RuntimeError, "Generic configuration was rolled back"
            ):
                self.run_transaction()

        self.assertEqual(
            (self.config_dest / "existing.conf").read_text(),
            "old generic\n",
        )
        self.assertFalse((self.config_dest / "new.conf").exists())

        self.assertEqual(
            (self.waybar_dest / "config.jsonc").read_text(),
            '{"old":true}\n',
        )
        self.assertFalse((self.waybar_dest / "style.css").exists())
        self.assertEqual(
            (self.waybar_dest / "unmanaged.txt").read_text(),
            "preserve me\n",
        )
        self.assertFalse(self.waybar.MANIFEST.exists())

    def test_validation_failure_prevents_deployment(self):
        with patch.object(
            self.waybar,
            "validate_source",
            side_effect=self.waybar.DeployError("injected validation failure"),
        ):
            with self.assertRaisesRegex(
                self.waybar.DeployError, "validation failure"
            ):
                self.run_transaction()

        self.assertEqual(
            (self.config_dest / "existing.conf").read_text(),
            "old generic\n",
        )
        self.assertFalse((self.config_dest / "new.conf").exists())
        self.assertFalse(self.waybar.MANIFEST.exists())

    def test_waybar_repeated_deployment_is_idempotent(self):
        files = self.waybar.collect_files()
        self.waybar.validate_source(files)
        self.waybar.deploy(files)

        before = {
            path.relative_to(self.waybar_dest): path.read_bytes()
            for path in self.waybar_dest.rglob("*")
            if path.is_file()
        }

        files = self.waybar.collect_files()
        self.waybar.validate_source(files)
        self.waybar.deploy(files)

        after = {
            path.relative_to(self.waybar_dest): path.read_bytes()
            for path in self.waybar_dest.rglob("*")
            if path.is_file()
        }

        self.assertEqual(before, after)

    def test_waybar_removes_unchanged_stale_managed_file(self):
        files = self.waybar.collect_files()
        self.waybar.validate_source(files)
        self.waybar.deploy(files)

        stale_name = "obsolete.css"
        original = b"previously managed content\\n"
        stale_destination = self.waybar_dest / stale_name
        stale_destination.write_bytes(original)

        manifest = self.waybar.load_manifest()
        manifest[stale_name] = self.waybar.sha256(original)
        self.waybar.MANIFEST.write_text(
            __import__("json").dumps(manifest)
        )

        self.waybar.deploy(files)

        self.assertFalse(stale_destination.exists())

    def test_waybar_preserves_modified_stale_managed_file(self):
        files = self.waybar.collect_files()
        self.waybar.validate_source(files)
        self.waybar.deploy(files)

        stale_name = "obsolete.css"
        original = b"previously managed content\\n"
        customized = b"user customization\\n"
        stale_destination = self.waybar_dest / stale_name
        stale_destination.write_bytes(customized)

        manifest = self.waybar.load_manifest()
        manifest[stale_name] = self.waybar.sha256(original)
        self.waybar.MANIFEST.write_text(
            __import__("json").dumps(manifest)
        )

        self.waybar.deploy(files)

        self.assertEqual(stale_destination.read_bytes(), customized)

    def test_missing_waybar_prevents_deployment(self):
        with patch.object(
            self.coordinator.shutil, "which", return_value=None
        ):
            with self.assertRaisesRegex(
                RuntimeError, "Waybar is not installed"
            ):
                self.run_transaction()

        self.assertEqual(
            (self.config_dest / "existing.conf").read_text(),
            "old generic\n",
        )
        self.assertFalse((self.config_dest / "new.conf").exists())


if __name__ == "__main__":
    unittest.main()
