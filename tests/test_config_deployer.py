import importlib.util
import tempfile
import unittest
from pathlib import Path


PROJECT_ROOT = Path(__file__).resolve().parents[1]
MODULE_PATH = PROJECT_ROOT / "installer/engines/config-deployer.py"

SPEC = importlib.util.spec_from_file_location(
    "config_deployer", MODULE_PATH
)
DEPLOYER = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(DEPLOYER)


class TestDestinationSafety(unittest.TestCase):

    def test_normal_destination(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            destination = root / "config" / "app"
            destination.mkdir(parents=True)

            DEPLOYER.reject_symlink_components(destination, root)

    def test_symlink_rejected(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            outside = root / "outside"
            outside.mkdir()

            link = root / "linked"
            link.symlink_to(outside, target_is_directory=True)

            with self.assertRaises(SystemExit):
                DEPLOYER.reject_symlink_components(
                    link / "config", root
                )

    def test_path_escape_rejected(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)

            with self.assertRaises(SystemExit):
                DEPLOYER.reject_symlink_components(
                    root.parent / "escape", root
                )


class TestTransactionRollback(unittest.TestCase):

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.target_dir = self.root / "target"
        self.backup_dir = self.root / "backup"

        self.target_dir.mkdir()
        self.backup_dir.mkdir()

        DEPLOYER.TRANSACTION_ACTIONS.clear()

    def tearDown(self):
        DEPLOYER.TRANSACTION_ACTIONS.clear()
        self.temp.cleanup()

    def test_existing_file_restored(self):
        target = self.target_dir / "existing.conf"
        backup = self.backup_dir / "existing.conf"

        target.write_text("modified")
        backup.write_text("original")

        DEPLOYER.TRANSACTION_ACTIONS.append(
            ("restore", target, backup)
        )

        self.assertTrue(DEPLOYER.rollback_deployment())
        self.assertEqual(target.read_text(), "original")

    def test_created_file_removed(self):
        target = self.target_dir / "created.conf"
        target.write_text("new")

        DEPLOYER.TRANSACTION_ACTIONS.append(
            ("remove", target, None)
        )

        self.assertTrue(DEPLOYER.rollback_deployment())
        self.assertFalse(target.exists())

    def test_transaction_state_cleared(self):
        DEPLOYER.TRANSACTION_ACTIONS.append(
            ("remove", self.target_dir / "missing.conf", None)
        )

        DEPLOYER.rollback_deployment()

        self.assertEqual(DEPLOYER.TRANSACTION_ACTIONS, [])


class TestDeploymentIntegrationRollback(unittest.TestCase):

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.source = self.root / "source"
        self.destination = self.root / "destination"
        self.backups = self.root / "backups"

        self.source.mkdir()
        self.destination.mkdir()
        self.backups.mkdir()

        DEPLOYER.TRANSACTION_ACTIONS.clear()

        from unittest.mock import patch

        self.patches = [
            patch.object(DEPLOYER, "validate_source", return_value=self.source),
            patch.object(DEPLOYER, "validate_destination", return_value=self.destination),
            patch.object(Path, "home", return_value=self.root),
        ]

        for item in self.patches:
            item.start()

    def tearDown(self):
        DEPLOYER.TRANSACTION_ACTIONS.clear()

        for item in reversed(self.patches):
            item.stop()

        self.temp.cleanup()

    def test_replaced_file_restored_after_rollback(self):
        source_file = self.source / "app.conf"
        source_file.write_text("new configuration")

        target = self.destination / "app.conf"
        target.write_text("original configuration")

        DEPLOYER.deploy_application(
            "test_app",
            {
                "config_source": "config/test",
                "config_destination": "~/test",
            },
            False,
            self.backups,
            {"backup": True},
        )

        self.assertEqual(target.read_text(), "new configuration")

        result = DEPLOYER.rollback_deployment()

        self.assertTrue(result)
        self.assertEqual(target.read_text(), "original configuration")

    def test_created_file_removed_after_rollback(self):
        source_file = self.source / "new.conf"
        source_file.write_text("new configuration")

        target = self.destination / "new.conf"

        from unittest.mock import patch

        with patch.object(
            DEPLOYER,
            "validate_source",
            return_value=self.source,
        ), patch.object(
            DEPLOYER,
            "validate_destination",
            return_value=self.destination,
        ), patch.object(
            Path,
            "home",
            return_value=self.root,
        ):
            DEPLOYER.deploy_application(
                "test_app",
                {
                    "config_source": "config/test",
                    "config_destination": "~/test",
                },
                False,
                self.backups,
                {"backup": True},
            )

        self.assertTrue(target.exists())

        result = DEPLOYER.rollback_deployment()

        self.assertTrue(result)
        self.assertFalse(target.exists())


class TestPartialDeploymentFailure(unittest.TestCase):

    def setUp(self):
        from unittest.mock import patch

        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.source = self.root / "source"
        self.destination = self.root / "destination"
        self.backups = self.root / "backups"

        self.source.mkdir()
        self.destination.mkdir()
        self.backups.mkdir()

        (self.source / "a.conf").write_text("new A")
        (self.source / "b.conf").write_text("new B")

        (self.destination / "a.conf").write_text("original A")
        (self.destination / "b.conf").write_text("original B")

        DEPLOYER.TRANSACTION_ACTIONS.clear()

        self.patches = [
            patch.object(DEPLOYER, "validate_source", return_value=self.source),
            patch.object(DEPLOYER, "validate_destination", return_value=self.destination),
            patch.object(Path, "home", return_value=self.root),
        ]

        for item in self.patches:
            item.start()

    def tearDown(self):
        DEPLOYER.TRANSACTION_ACTIONS.clear()

        for item in reversed(self.patches):
            item.stop()

        self.temp.cleanup()

    def test_partial_failure_can_be_rolled_back(self):
        from unittest.mock import patch

        real_replace = DEPLOYER.os.replace
        calls = 0

        def failing_replace(source, destination):
            nonlocal calls
            calls += 1

            if calls == 2:
                raise OSError("Simulated deployment failure")

            return real_replace(source, destination)

        with patch.object(DEPLOYER.os, "replace", side_effect=failing_replace):
            with self.assertRaises(OSError):
                DEPLOYER.deploy_application(
                    "test_app",
                    {
                        "config_source": "config/test",
                        "config_destination": "~/test",
                    },
                    False,
                    self.backups,
                    {"backup": True},
                )

        self.assertEqual(
            (self.destination / "a.conf").read_text(),
            "new A",
        )

        self.assertTrue(DEPLOYER.rollback_deployment())

        self.assertEqual(
            (self.destination / "a.conf").read_text(),
            "original A",
        )
        self.assertEqual(
            (self.destination / "b.conf").read_text(),
            "original B",
        )


if __name__ == "__main__":
    unittest.main()


class TestDeployApplication(unittest.TestCase):

    def setUp(self):
        from unittest.mock import patch

        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.source = self.root / "source"
        self.destination = self.root / "destination"
        self.backups = self.root / "backups"

        self.source.mkdir()
        self.destination.mkdir()
        self.backups.mkdir()

        self.patches = [
            patch.object(DEPLOYER, "validate_source", return_value=self.source),
            patch.object(DEPLOYER, "validate_destination", return_value=self.destination),
            patch.object(Path, "home", return_value=self.root),
        ]

        for item in self.patches:
            item.start()

        DEPLOYER.TRANSACTION_ACTIONS.clear()

    def tearDown(self):
        from unittest.mock import patch

        DEPLOYER.TRANSACTION_ACTIONS.clear()

        for item in reversed(self.patches):
            item.stop()

        self.temp.cleanup()

    def deploy(self, name="test_app", dry_run=False):
        DEPLOYER.deploy_application(
            name,
            {"config_source": "config/test", "config_destination": "~/test"},
            dry_run,
            self.backups,
            {"backup": True},
        )

    def test_new_file_created(self):
        source_file = self.source / "app.conf"
        source_file.write_text("new configuration")

        self.deploy()

        target = self.destination / "app.conf"
        self.assertEqual(target.read_text(), "new configuration")
        self.assertEqual(len(DEPLOYER.TRANSACTION_ACTIONS), 1)
        self.assertEqual(DEPLOYER.TRANSACTION_ACTIONS[0][0], "remove")

    def test_existing_file_backed_up_before_replacement(self):
        source_file = self.source / "app.conf"
        source_file.write_text("new configuration")

        target = self.destination / "app.conf"
        target.write_text("original configuration")

        self.deploy()

        backup = self.backups / "test_app" / "app.conf"

        self.assertEqual(target.read_text(), "new configuration")
        self.assertEqual(backup.read_text(), "original configuration")
        self.assertEqual(DEPLOYER.TRANSACTION_ACTIONS[0][0], "restore")

    def test_dry_run_does_not_modify_filesystem(self):
        source_file = self.source / "app.conf"
        source_file.write_text("new configuration")

        target = self.destination / "app.conf"
        target.write_text("original configuration")

        self.deploy(dry_run=True)

        self.assertEqual(target.read_text(), "original configuration")
        self.assertFalse((self.backups / "test_app").exists())
        self.assertEqual(DEPLOYER.TRANSACTION_ACTIONS, [])

    def test_quickshell_argus_service_is_preserved(self):
        source_dir = self.source / "services"
        source_dir.mkdir()

        source_file = source_dir / "ArgusService.qml"
        source_file.write_text("project version")

        target_dir = self.destination / "services"
        target_dir.mkdir()

        target = target_dir / "ArgusService.qml"
        target.write_text("user-managed version")

        self.deploy(name="quickshell")

        self.assertEqual(target.read_text(), "user-managed version")
        self.assertEqual(DEPLOYER.TRANSACTION_ACTIONS, [])
