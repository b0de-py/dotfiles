#!/usr/bin/env python3
"""Testes do cpu-detailed.py com pastas de sensores falsas: python3 waybar/test_cpu_detailed.py"""
import importlib.util
import tempfile
import unittest
from pathlib import Path

spec = importlib.util.spec_from_file_location("cpu_detailed", Path(__file__).with_name("cpu-detailed.py"))
cpu_detailed = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cpu_detailed)

RYZEN = "AMD Ryzen 7 5800X 8-Core Processor"
INTEL = "12th Gen Intel(R) Core(TM) i7-1255U"


class SensorsTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        (self.root / "hwmon").mkdir()

    def monitor(self, cpu, *sensors):
        for i, files in enumerate(sensors):
            folder = self.root / "hwmon" / f"hwmon{i}"
            folder.mkdir()
            for name, value in files.items():
                (folder / name).write_text(f"{value}\n")
        (self.root / "cpuinfo").write_text(f"processor\t: 0\nmodel name\t: {cpu}\n")
        return cpu_detailed.CPUMonitor(self.root / "hwmon", self.root / "cpuinfo")

    def test_amd(self):
        m = self.monitor(RYZEN, {"name": "nvme", "temp1_input": 30000},
                         {"name": "k10temp", "temp1_input": 61500, "temp1_label": "Tctl"})
        self.assertEqual(m.get_temperature(), 61.5)
        self.assertEqual(m.get_power(100), 105.0)
        self.assertRegex(m.get_output()["text"], r"\d+% 62°C \d+\.\dW$")

    def test_intel(self):
        m = self.monitor(INTEL, {"name": "nvme", "temp1_input": 30000},
                         {"name": "coretemp", "temp1_input": 52000, "temp1_label": "Package id 0",
                          "temp2_input": 48000, "temp2_label": "Core 0"})
        self.assertEqual(m.get_temperature(), 52.0)
        self.assertIsNone(m.get_power(100))
        out = m.get_output()
        self.assertRegex(out["text"], r"\d+% 52°C$")
        self.assertNotIn("⚡", out["tooltip"])

    def test_intel_package_is_not_temp1(self):
        m = self.monitor(INTEL, {"name": "coretemp", "temp1_input": 48000, "temp1_label": "Core 0",
                                 "temp3_input": 55000, "temp3_label": "Package id 0"})
        self.assertEqual(m.get_temperature(), 55.0)

    def test_no_sensor(self):
        out = self.monitor(INTEL).get_output()
        self.assertRegex(out["text"], r"\d+%$")
        self.assertNotIn("°", out["text"] + out["tooltip"])
        self.assertEqual(out["class"], "good")

    def test_no_hwmon_folder(self):
        m = cpu_detailed.CPUMonitor(self.root / "nada", self.root / "nada")
        self.assertIsNone(m.get_temperature())
        self.assertIsNone(m.get_power(50))

    def test_power_sensor(self):
        m = self.monitor(INTEL, {"name": "zenpower", "power1_input": 42500000})
        self.assertEqual(m.get_power(100), 42.5)

    def test_estimate_only_on_5800x(self):
        self.assertIsNone(self.monitor("AMD Ryzen 7 5800X3D 8-Core Processor").get_power(50))


if __name__ == "__main__":
    unittest.main()
