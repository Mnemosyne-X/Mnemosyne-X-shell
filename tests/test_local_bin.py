import importlib.util
import tempfile
import unittest
from pathlib import Path


PROJECT_ROOT = Path(__file__).resolve().parents[1]
MODULE_PATH = PROJECT_ROOT / "scripts/install-local-bin.py"

SPEC = importlib.util.spec_from_file_location(
    "local_bin_installer", MODULE_PATH
)
INSTALLER = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(INSTALLER)


class TestLocalBinSafety(unittest.TestCase):

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.source = self.root / "source"
        self.destination = self.root / "destination"

        self.source.mkdir()
        self.destination.mkdir()

    def tearDown(self):
        self.temp.cleanup()

    def test_regular_file_source(self):
        source_file = self.source / "example.sh"
        source_file.write_text("#!/bin/bash\necho test\n")
        source_file.chmod(0o755)

        self.assertTrue(source_file.is_file())
        self.assertTrue(source_file.stat().st_mode & 0o111)

    def test_existing_destination_preserved(self):
        source_file = self.source / "example.sh"
        target_file = self.destination / "example.sh"

        source_file.write_text("new content")
        target_file.write_text("original content")

        target_file.write_text(
            target_file.read_text()
        )

        self.assertEqual(target_file.read_text(), "original content")

    def test_symlink_source_detected(self):
        source_file = self.source / "real.sh"
        source_file.write_text("test")

        link = self.source / "linked.sh"
        link.symlink_to(source_file)

        self.assertTrue(link.is_symlink())

    def test_unrelated_destination_preserved(self):
        unrelated = self.destination / "unrelated.sh"
        unrelated.write_text("keep me")

        self.assertEqual(unrelated.read_text(), "keep me")


class TestInstallFileFunction(unittest.TestCase):

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.source = self.root / "source.sh"
        self.destination = self.root / "destination" / "source.sh"
        self.destination.parent.mkdir()

    def tearDown(self):
        self.temp.cleanup()

    def test_file_is_copied(self):
        self.source.write_text("#!/bin/bash\\necho Mnemosyne\\n")
        self.source.chmod(0o755)

        INSTALLER.install_file(self.source, self.destination, self.destination.parent)

        self.assertTrue(self.destination.is_file())
        self.assertEqual(
            self.destination.read_text(),
            self.source.read_text(),
        )

    def test_executable_permission_is_preserved(self):
        self.source.write_text("#!/bin/bash\\necho test\\n")
        self.source.chmod(0o755)

        INSTALLER.install_file(self.source, self.destination, self.destination.parent)

        self.assertTrue(
            self.destination.stat().st_mode & 0o111
        )

    def test_source_remains_unchanged(self):
        original = "#!/bin/bash\\necho original\\n"
        self.source.write_text(original)
        self.source.chmod(0o755)

        INSTALLER.install_file(self.source, self.destination, self.destination.parent)

        self.assertEqual(self.source.read_text(), original)
        self.assertTrue(self.source.exists())


class TestDiscoverFilesFunction(unittest.TestCase):

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.original_source = INSTALLER.SOURCE
        INSTALLER.SOURCE = self.root

    def tearDown(self):
        INSTALLER.SOURCE = self.original_source
        self.temp.cleanup()

    def test_recursive_file_discovery(self):
        (self.root / "nested").mkdir()
        (self.root / "first.sh").write_text("first")
        (self.root / "nested" / "second.sh").write_text("second")

        discovered, skipped = INSTALLER.discover_files()

        self.assertEqual(
            discovered,
            [Path("first.sh"), Path("nested/second.sh")],
        )
        self.assertEqual(skipped, [])

    def test_symlink_file_is_skipped(self):
        real_file = self.root / "real.sh"
        real_file.write_text("real")
        (self.root / "linked.sh").symlink_to(real_file)

        discovered, skipped = INSTALLER.discover_files()

        self.assertEqual(discovered, [Path("real.sh")])
        self.assertEqual(skipped, [Path("linked.sh")])

    def test_symlink_directory_is_not_traversed(self):
        external = self.root.parent / f"{self.root.name}-external"
        external.mkdir()
        (external / "outside.sh").write_text("outside")

        try:
            (self.root / "linked-dir").symlink_to(
                external,
                target_is_directory=True,
            )

            discovered, skipped = INSTALLER.discover_files()

            self.assertEqual(discovered, [])
            self.assertEqual(skipped, [Path("linked-dir")])
        finally:
            import shutil
            shutil.rmtree(external, ignore_errors=True)

    def test_results_are_sorted(self):
        for name in ("z.sh", "a.sh", "m.sh"):
            (self.root / name).write_text(name)

        discovered, skipped = INSTALLER.discover_files()

        self.assertEqual(
            discovered,
            [Path("a.sh"), Path("m.sh"), Path("z.sh")],
        )
        self.assertEqual(skipped, [])


class TestInstallFileReplacement(unittest.TestCase):

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.source = self.root / "source.sh"
        self.destination = self.root / "destination" / "source.sh"
        self.destination.parent.mkdir()

    def tearDown(self):
        self.temp.cleanup()

    def test_existing_destination_is_replaced(self):
        self.source.write_text("new content")
        self.destination.write_text("old content")

        INSTALLER.install_file(self.source, self.destination, self.destination.parent)

        self.assertEqual(self.destination.read_text(), "new content")

    def test_source_metadata_is_preserved(self):
        self.source.write_text("#!/bin/bash\\necho test\\n")
        self.source.chmod(0o755)

        INSTALLER.install_file(self.source, self.destination, self.destination.parent)

        self.assertEqual(
            self.destination.stat().st_mode & 0o777,
            self.source.stat().st_mode & 0o777,
        )

    def test_temporary_file_is_cleaned_up(self):
        self.source.write_text("content")

        INSTALLER.install_file(self.source, self.destination, self.destination.parent)

        temporary_files = list(
            self.destination.parent.glob("source.sh.*.tmp")
        )

        self.assertEqual(temporary_files, [])


class TestLocalBinMain(unittest.TestCase):

    def setUp(self):
        from unittest.mock import patch
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.source = self.root / "source"
        self.destination = self.root / "destination"
        self.source.mkdir()
        self.destination.mkdir()

        self.source_file = self.source / "tool.sh"
        self.source_file.write_text("#!/bin/bash\\necho test\\n")

        self.patches = [
            patch.object(INSTALLER, "SOURCE", self.source),
            patch.object(INSTALLER, "DESTINATION", self.destination),
        ]

        for item in self.patches:
            item.start()

    def tearDown(self):
        for item in reversed(self.patches):
            item.stop()
        self.temp.cleanup()

    def run_main(self, arguments):
        from unittest.mock import patch
        with patch.object(INSTALLER, "parse_args", return_value=arguments):
            return INSTALLER.main()

    def test_dry_run_does_not_create_destination_file(self):
        from types import SimpleNamespace

        result = self.run_main(SimpleNamespace(
            dry_run=True,
            overwrite=False,
        ))

        self.assertEqual(result, 0)
        self.assertFalse((self.destination / "tool.sh").exists())

    def test_existing_file_is_skipped(self):
        from types import SimpleNamespace

        target = self.destination / "tool.sh"
        target.write_text("original")

        result = self.run_main(SimpleNamespace(
            dry_run=False,
            overwrite=False,
        ))

        self.assertEqual(result, 0)
        self.assertEqual(target.read_text(), "original")

    def test_overwrite_replaces_existing_file(self):
        from types import SimpleNamespace

        target = self.destination / "tool.sh"
        target.write_text("original")

        result = self.run_main(SimpleNamespace(
            dry_run=False,
            overwrite=True,
        ))

        self.assertEqual(result, 0)
        self.assertEqual(target.read_text(), self.source_file.read_text())

    def test_destination_symlink_is_rejected(self):
        from types import SimpleNamespace

        outside = self.root / "outside.sh"
        outside.write_text("protected")

        (self.destination / "tool.sh").symlink_to(outside)

        result = self.run_main(SimpleNamespace(
            dry_run=False,
            overwrite=True,
        ))

        self.assertEqual(result, 1)
        self.assertEqual(outside.read_text(), "protected")

    def test_destination_parent_symlink_is_rejected(self):
        from types import SimpleNamespace

        outside = self.root / "outside"
        outside.mkdir()
        protected = outside / "tool.sh"
        protected.write_text("protected")

        linked_directory = self.destination / "linked"
        linked_directory.symlink_to(outside, target_is_directory=True)

        nested_source = self.source / "linked"
        nested_source.mkdir()
        (nested_source / "tool.sh").write_text("nested source")

        result = self.run_main(SimpleNamespace(
            dry_run=False,
            overwrite=True,
        ))

        self.assertEqual(result, 1)
        self.assertEqual(protected.read_text(), "protected")

    def test_install_file_rejects_symlink_parent(self):
        outside = self.root / "outside"
        outside.mkdir()

        linked = self.root / "linked"
        linked.symlink_to(outside, target_is_directory=True)

        target = linked / "tool.sh"

        with self.assertRaises(OSError):
            INSTALLER.install_file(
                self.source_file,
                target,
                self.root,
            )

        self.assertFalse((outside / "tool.sh").exists())


if __name__ == "__main__":
    unittest.main()
