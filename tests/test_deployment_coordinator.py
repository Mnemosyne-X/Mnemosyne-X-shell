import importlib.util
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch


ROOT = Path(__file__).resolve().parents[1]
COORDINATOR_PATH = ROOT / "installer/engines/deployment-coordinator.py"

spec = importlib.util.spec_from_file_location(
    "deployment_coordinator",
    COORDINATOR_PATH,
)
coordinator = importlib.util.module_from_spec(spec)
spec.loader.exec_module(coordinator)


class DeploymentCoordinatorTests(unittest.TestCase):

    def setUp(self):
        self.calls = []
        self.actions = [("restore", "existing", "backup")]

        self.config = SimpleNamespace(
            TRANSACTION_ACTIONS=self.actions,
            deploy_all=lambda dry_run: self.calls.append(
                ("config_deploy", dry_run)
            ),
            rollback_deployment=lambda: (
                self.calls.append(("config_rollback",)) or True
            ),
        )

        self.waybar = SimpleNamespace(
            collect_files=lambda: ["waybar-file"],
            validate_source=lambda files: self.calls.append(
                ("validate", files)
            ),
            deploy=lambda files: self.calls.append(
                ("waybar_deploy", files)
            ),
        )

        self.load_patch = patch.object(
            coordinator,
            "load_engine",
            side_effect=[self.config, self.waybar],
        )
        self.load_patch.start()
        self.addCleanup(self.load_patch.stop)

        self.which_patch = patch.object(
            coordinator.shutil,
            "which",
            return_value="/usr/bin/waybar",
        )
        self.which_patch.start()
        self.addCleanup(self.which_patch.stop)

    def test_success_commits_both_engines(self):
        coordinator.run_transaction()

        self.assertIn(("config_deploy", False), self.calls)
        self.assertIn(("waybar_deploy", ["waybar-file"]), self.calls)
        self.assertEqual(self.actions, [])

        self.assertNotIn(("config_rollback",), self.calls)

    def test_waybar_failure_rolls_back_generic_deployment(self):
        def fail_waybar(files):
            raise RuntimeError("simulated Waybar failure")

        self.waybar.deploy = fail_waybar

        with self.assertRaisesRegex(
            RuntimeError,
            "Generic configuration was rolled back",
        ):
            coordinator.run_transaction()

        self.assertIn(("config_rollback",), self.calls)

    def test_incomplete_generic_rollback_is_critical(self):
        def fail_waybar(files):
            raise RuntimeError("simulated Waybar failure")

        self.waybar.deploy = fail_waybar
        self.config.rollback_deployment = lambda: False

        with self.assertRaisesRegex(
            RuntimeError,
            "Generic rollback incomplete",
        ):
            coordinator.run_transaction()

    def test_missing_waybar_prevents_deployment(self):
        with patch.object(coordinator.shutil, "which", return_value=None):
            with self.assertRaisesRegex(RuntimeError, "Waybar is not installed"):
                coordinator.run_transaction()

        self.assertNotIn(("config_deploy", False), self.calls)
        self.assertNotIn(("config_rollback",), self.calls)


if __name__ == "__main__":
    unittest.main()
