#!/usr/bin/env python3

import importlib.util
import json
import os
import shutil
import tempfile
import unittest

from contextlib import redirect_stdout
from io import StringIO
from pathlib import Path
from unittest.mock import patch


SCRIPT = Path(__file__).resolve().parents[1] / "scripts/configure-temperature.py"

spec = importlib.util.spec_from_file_location("temperature", SCRIPT)
temperature = importlib.util.module_from_spec(spec)
spec.loader.exec_module(temperature)


def make_hwmon(root, index, name, label, value):
    physical = (
        root.parent
        / "devices"
        / f"device{index}"
        / "hwmon"
        / f"hwmon{index}"
    )
    physical.mkdir(parents=True)

    (physical / "name").write_text(name + "\n")
    (physical / "temp1_input").write_text(str(value) + "\n")
    (physical / "temp1_label").write_text(label + "\n")

    device = root / f"hwmon{index}"
    device.symlink_to(physical, target_is_directory=True)

    return device


def make_thermal(root, index, zone_type, value):
    zone = root / f"thermal_zone{index}"
    zone.mkdir(parents=True)

    (zone / "type").write_text(zone_type + "\n")
    (zone / "temp").write_text(str(value) + "\n")

    return zone


class TemperatureTests(unittest.TestCase):

    def setUp(self):
        self.tempdir = tempfile.TemporaryDirectory()
        self.root = Path(self.tempdir.name)

        self.hwmon = self.root / "hwmon"
        self.thermal = self.root / "thermal"

        self.hwmon.mkdir()
        self.thermal.mkdir()

        self.old_hwmon = temperature.HWMON
        self.old_thermal = temperature.THERMAL
        self.old_target = temperature.TARGET

        temperature.HWMON = self.hwmon
        temperature.THERMAL = self.thermal

    def tearDown(self):
        temperature.HWMON = self.old_hwmon
        temperature.THERMAL = self.old_thermal
        temperature.TARGET = self.old_target

        self.tempdir.cleanup()

    def clear_hwmon(self):
        for item in self.hwmon.iterdir():
            if item.is_symlink():
                item.unlink()
            else:
                shutil.rmtree(item)

    def clear_thermal(self):
        for item in self.thermal.iterdir():
            shutil.rmtree(item)

    # --------------------------------------------------------
    # SENSOR DISCOVERY
    # --------------------------------------------------------

    def test_amd_k10temp(self):
        make_hwmon(self.hwmon, 0, "k10temp", "Tctl", 42000)

        result = temperature.discover_hwmon()

        self.assertTrue(result)
        self.assertEqual(result[0]["name"], "k10temp")
        self.assertEqual(result[0]["temperature"], 42.0)

    def test_intel_coretemp(self):
        make_hwmon(
            self.hwmon, 0, "coretemp", "Package id 0", 45000
        )

        result = temperature.discover_hwmon()

        self.assertTrue(result)
        self.assertEqual(result[0]["name"], "coretemp")

    def test_generic_cpu_label(self):
        make_hwmon(
            self.hwmon, 0, "generic_sensor", "CPU", 44000
        )

        result = temperature.discover_hwmon()

        self.assertTrue(result)
        self.assertEqual(result[0]["name"], "generic_sensor")

    def test_gpu_is_not_selected_as_cpu(self):
        make_hwmon(
            self.hwmon, 0, "amdgpu", "edge", 50000
        )

        self.assertEqual(temperature.discover_hwmon(), [])

    def test_nvme_is_not_selected_as_cpu(self):
        make_hwmon(
            self.hwmon, 0, "nvme", "Composite", 35000
        )

        self.assertEqual(temperature.discover_hwmon(), [])

    def test_duplicate_driver_names(self):
        make_hwmon(
            self.hwmon, 0, "k10temp", "Tctl", 42000
        )

        make_hwmon(
            self.hwmon, 1, "k10temp", "Tdie", 40000
        )

        result = temperature.discover_hwmon()

        self.assertEqual(len(result), 2)
        self.assertTrue(all(not item["unique_name"] for item in result))
        self.assertNotEqual(result[0]["path"], result[1]["path"])

        properties = temperature.build_sensor_properties(
            result[0], "    "
        )

        self.assertIn("hwmon-path-abs", properties)
        self.assertIn("input-filename", properties)
        self.assertNotIn('"hwmon-name"', properties)

    # --------------------------------------------------------
    # INVALID SENSOR DATA
    # --------------------------------------------------------

    def test_invalid_sensor_reading(self):
        device = make_hwmon(
            self.hwmon, 0, "k10temp", "Tctl", 42000
        )

        (device / "temp1_input").write_text("invalid\n")

        self.assertEqual(temperature.discover_hwmon(), [])

    def test_out_of_range_sensor_reading(self):
        make_hwmon(
            self.hwmon, 0, "k10temp", "Tctl", 200000
        )

        self.assertEqual(temperature.discover_hwmon(), [])

    def test_missing_sensor_value(self):
        device = make_hwmon(
            self.hwmon, 0, "k10temp", "Tctl", 42000
        )

        (device / "temp1_input").unlink()

        self.assertEqual(temperature.discover_hwmon(), [])

    # --------------------------------------------------------
    # THERMAL ZONE FALLBACK
    # --------------------------------------------------------

    def test_thermal_zone_cpu_preferred(self):
        make_thermal(self.thermal, 0, "acpitz", 39000)
        make_thermal(self.thermal, 1, "x86_pkg_temp", 47000)

        result = temperature.discover_thermal_zone()

        self.assertTrue(result)
        self.assertEqual(result[0]["type"], "x86_pkg_temp")

    def test_thermal_zone_cpu_fallback(self):
        make_thermal(self.thermal, 0, "acpitz", 39000)

        result = temperature.discover_thermal_zone()

        self.assertTrue(result)
        self.assertEqual(result[0]["type"], "acpitz")

    def test_unrelated_thermal_zone_rejected(self):
        make_thermal(self.thermal, 0, "wifi_thermal", 39000)

        self.assertEqual(temperature.discover_thermal_zone(), [])

    # --------------------------------------------------------
    # JSONC VALIDATION
    # --------------------------------------------------------

    def test_jsonc_trailing_commas(self):
        content = '''
        {
            "temperature": {
                "interval": 5,
            },
        }
        '''

        temperature.validate_jsonc(content)

    def test_comma_inside_string_preserved(self):
        content = '''
        {
            "format": "CPU, {temperatureC}°C",
            "tooltip": "one,two,three"
        }
        '''

        temperature.validate_jsonc(content)

        cleaned = temperature.strip_jsonc_trailing_commas(content)

        self.assertIn("CPU, {temperatureC}°C", cleaned)
        self.assertIn("one,two,three", cleaned)

    def test_jsonc_comments(self):
        content = '''
        {
            // Temperature configuration
            "format": "CPU, {temperatureC}°C",
            /* Optional settings */
            "interval": 5,
        }
        '''

        temperature.validate_jsonc(content)

    def test_invalid_json_rejected(self):
        content = '{"temperature": { invalid }}'

        with self.assertRaises(json.JSONDecodeError):
            temperature.validate_jsonc(content)

    # --------------------------------------------------------
    # STRUCTURAL JSONC DISCOVERY
    # --------------------------------------------------------

    def test_comment_and_string_ignored(self):
        content = """{
  // "temperature": { "interval": 99 },
  "description": "\\"temperature\\": {",
  "temperature": {
    "interval": 5
  }
}
"""
        match, start, end = temperature.find_temperature_block(content)

        self.assertEqual(match.group(1), "  ")
        self.assertIn('"interval": 5', content[start:end])
        self.assertNotIn("99", content[start:end])

    def test_nested_temperature_ignored(self):
        content = """{
  "custom": {
    "temperature": {
      "interval": 99
    }
  },
  "temperature": {
    "interval": 5
  }
}
"""
        _, start, end = temperature.find_temperature_block(content)

        self.assertIn('"interval": 5', content[start:end])
        self.assertNotIn("99", content[start:end])

    def test_array_nested_temperature_ignored(self):
        content = """{
  "custom": [
    {
      "temperature": {
        "interval": 99
      }
    }
  ],
  "temperature": {
    "interval": 5
  }
}
"""
        _, start, end = temperature.find_temperature_block(content)

        self.assertIn('"interval": 5', content[start:end])
        self.assertNotIn("99", content[start:end])

    def test_duplicate_top_level_temperature_rejected(self):
        content = """{
  "temperature": {
    "interval": 5
  },
  "temperature": {
    "interval": 10
  }
}
"""
        with self.assertRaises(RuntimeError):
            temperature.find_temperature_block(content)

    def test_nested_only_temperature_rejected(self):
        content = """{
  "custom": {
    "temperature": {
      "interval": 5
    }
  }
}
"""
        with self.assertRaises(RuntimeError):
            temperature.find_temperature_block(content)

    # --------------------------------------------------------
    # CONFIGURATION SAFETY
    # --------------------------------------------------------

    def make_config(self):
        target = self.root / "config.jsonc"

        target.write_text('''{
  "temperature": {
    "interval": 5,
    "format": "CPU {temperatureC}°C",
    "on-click": "psensor"
  }
}
''')

        target.chmod(0o644)
        temperature.TARGET = target

        return target

    def test_no_sensor_preserves_original(self):
        target = self.make_config()
        original = target.read_bytes()

        output = StringIO()

        with redirect_stdout(output):
            result = temperature.main()

        self.assertEqual(result, 1)
        self.assertEqual(target.read_bytes(), original)
        self.assertEqual(
            list(self.root.glob("config.jsonc.bak.*")), []
        )

    def test_configuration_idempotency(self):
        target = self.make_config()

        make_hwmon(
            self.hwmon, 0, "k10temp", "Tctl", 42000
        )

        first_output = StringIO()

        with redirect_stdout(first_output):
            first_result = temperature.main()

        self.assertEqual(first_result, 0)

        first_content = target.read_bytes()
        first_backups = list(
            self.root.glob("config.jsonc.bak.*")
        )

        self.assertEqual(len(first_backups), 1)

        second_output = StringIO()

        with redirect_stdout(second_output):
            second_result = temperature.main()

        self.assertEqual(second_result, 0)
        self.assertEqual(target.read_bytes(), first_content)

        second_backups = list(
            self.root.glob("config.jsonc.bak.*")
        )

        self.assertEqual(len(second_backups), 1)
        self.assertIn(
            "already up to date",
            second_output.getvalue().lower()
        )

    def test_backup_and_permissions(self):
        target = self.make_config()

        make_hwmon(
            self.hwmon, 0, "k10temp", "Tctl", 42000
        )

        original = target.read_bytes()

        with redirect_stdout(StringIO()):
            result = temperature.main()

        self.assertEqual(result, 0)
        self.assertEqual(target.stat().st_mode & 0o777, 0o644)

        backups = list(
            self.root.glob("config.jsonc.bak.*")
        )

        self.assertEqual(len(backups), 1)
        self.assertEqual(backups[0].read_bytes(), original)

    def test_backup_failure_preserves_original(self):
        target = self.make_config()
        original = target.read_bytes()

        with unittest.mock.patch.object(
            temperature.shutil,
            "copy2",
            side_effect=OSError("Simulated backup failure"),
        ):
            with self.assertRaises(OSError):
                temperature.save_configuration(
                    '{"temperature": {"interval": 10}}'
                )

        self.assertEqual(target.read_bytes(), original)

        backups = list(
            self.root.glob("config.jsonc.bak.*")
        )
        self.assertEqual(backups, [])

        temporary_files = list(
            self.root.glob("config.jsonc.*")
        )
        self.assertEqual(temporary_files, [])

    def test_existing_custom_settings_preserved(self):
        target = self.make_config()

        make_hwmon(
            self.hwmon, 0, "k10temp", "Tctl", 42000
        )

        with redirect_stdout(StringIO()):
            result = temperature.main()

        self.assertEqual(result, 0)

        content = target.read_text()

        self.assertIn('"interval": 5', content)
        self.assertIn('"format": "CPU {temperatureC}°C"', content)
        self.assertIn('"on-click": "psensor"', content)

        temperature.validate_jsonc(content)


if __name__ == "__main__":
    unittest.main(verbosity=2)
