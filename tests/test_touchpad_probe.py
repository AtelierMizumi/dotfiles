"""Tests for scripts/touchpad-probe, fed with synthetic evdev streams."""

import json
import random
import struct
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROBE = ROOT / "scripts" / "touchpad-probe"

EV_SYN, EV_ABS = 0, 3
SYN_REPORT = 0
ABS_MT_SLOT, ABS_MT_POSITION_X, ABS_MT_POSITION_Y = 0x2F, 0x35, 0x36
ABS_MT_TOOL_TYPE, ABS_MT_TRACKING_ID = 0x37, 0x39
MT_TOOL_PALM = 2


class Stream:
    """Builds a struct input_event byte stream (64-bit timeval)."""

    def __init__(self):
        self.data = bytearray()
        self.t_us = 1_000_000

    def ev(self, etype, code, value):
        self.data += struct.pack("qqHHi", self.t_us // 1_000_000, self.t_us % 1_000_000, etype, code, value)

    def frame(self, step_us):
        self.ev(EV_SYN, SYN_REPORT, 0)
        self.t_us += step_us

    def touch(self, slot, tracking_id, x, y, tool=None):
        self.ev(EV_ABS, ABS_MT_SLOT, slot)
        self.ev(EV_ABS, ABS_MT_TRACKING_ID, tracking_id)
        if tool is not None:
            self.ev(EV_ABS, ABS_MT_TOOL_TYPE, tool)
        self.ev(EV_ABS, ABS_MT_POSITION_X, x)
        self.ev(EV_ABS, ABS_MT_POSITION_Y, y)

    def move(self, slot, x, y):
        self.ev(EV_ABS, ABS_MT_SLOT, slot)
        self.ev(EV_ABS, ABS_MT_POSITION_X, x)
        self.ev(EV_ABS, ABS_MT_POSITION_Y, y)

    def lift(self, slot):
        self.ev(EV_ABS, ABS_MT_SLOT, slot)
        self.ev(EV_ABS, ABS_MT_TRACKING_ID, -1)


def run_probe(stream, *extra):
    with tempfile.NamedTemporaryFile(suffix=".evdev") as f:
        f.write(stream.data)
        f.flush()
        out = subprocess.run(
            ["python3", "-I", str(PROBE), "--input", f.name, "--resolution", "12", "--json", *extra],
            capture_output=True, text=True, check=True,
        )
    return json.loads(out.stdout)


class TouchpadProbeTest(unittest.TestCase):
    def test_report_rate_from_frame_intervals(self):
        s = Stream()
        s.touch(0, 1, 600, 400)
        s.frame(7000)  # ~142.9 Hz
        for i in range(100):
            s.move(0, 600 + i, 400)
            s.frame(7000)
        s.lift(0)
        s.frame(7000)
        result = run_probe(s)
        self.assertAlmostEqual(result["report_rate_hz"], 142.9, delta=0.5)

    def test_gaps_between_touches_are_not_counted_as_frames(self):
        s = Stream()
        for touch in range(2):
            s.touch(0, touch + 1, 600, 400)
            s.frame(8000)
            for i in range(50):
                s.move(0, 600 + i, 400)
                s.frame(8000)
            s.lift(0)
            s.frame(2_000_000)  # two seconds with no finger
        result = run_probe(s)
        self.assertAlmostEqual(result["report_rate_hz"], 125.0, delta=0.5)

    def test_still_finger_jitter_in_millimetres(self):
        rng = random.Random(1)
        s = Stream()
        s.touch(0, 1, 600, 400)
        s.frame(7000)
        for _ in range(3000):  # white noise, sigma 6 units = 0.5 mm per axis at 12 units/mm
            s.move(0, round(600 + rng.gauss(0, 6)), round(400 + rng.gauss(0, 6)))
            s.frame(7000)
        s.lift(0)
        s.frame(7000)
        result = run_probe(s)
        self.assertAlmostEqual(result["still_jitter_mm"], 0.5, delta=0.05)

    def test_max_fingers_and_palm_frames(self):
        s = Stream()
        s.touch(0, 1, 300, 300)
        s.touch(1, 2, 700, 300)
        s.touch(2, 3, 900, 600, tool=MT_TOOL_PALM)
        s.frame(7000)
        s.lift(2)
        s.frame(7000)
        s.lift(0)
        s.lift(1)
        s.frame(7000)
        result = run_probe(s)
        self.assertEqual(result["max_fingers"], 3)
        self.assertEqual(result["palm_touches"], 1)

    def test_empty_stream_reports_no_contacts(self):
        result = run_probe(Stream())
        self.assertEqual(result["contact_frames"], 0)
        self.assertIsNone(result["report_rate_hz"])


def load_probe_module():
    import importlib.machinery
    import importlib.util

    loader = importlib.machinery.SourceFileLoader("touchpad_probe", str(PROBE))
    spec = importlib.util.spec_from_loader("touchpad_probe", loader)
    module = importlib.util.module_from_spec(spec)
    loader.exec_module(module)
    return module


class GuidedHelpersTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.probe = load_probe_module()

    def test_has_touch_sees_a_new_tracking_id(self):
        s = Stream()
        s.touch(0, 7, 600, 400)
        s.frame(7000)
        self.assertTrue(self.probe.has_touch(bytes(s.data)))

    def test_has_touch_ignores_lifts_and_empty_data(self):
        s = Stream()
        s.lift(0)
        s.frame(7000)
        self.assertFalse(self.probe.has_touch(bytes(s.data)))
        self.assertFalse(self.probe.has_touch(b""))

    def healthy(self, **overrides):
        phases = {
            "still": {"still_jitter_mm": 0.02, "contact_frames": 500},
            "move": {"report_rate_hz": 138.9, "frame_interval_p95_ms": 7.3, "contact_frames": 600},
            "palm": {"palm_touches": 1, "contact_frames": 300},
            "two_fingers": {"max_fingers": 2, "contact_frames": 400},
        }
        for path, value in overrides.items():
            phase, key = path.split(".")
            phases[phase][key] = value
        return self.probe.verdicts(phases)

    def test_healthy_pad_only_needs_speed_tuning(self):
        text = " ".join(self.healthy())
        self.assertIn("accel-speed", text)
        self.assertNotIn("plugin", text)
        self.assertNotIn("I2C", text)

    def test_noisy_still_finger_suggests_smoothing_plugin(self):
        self.assertIn("plugin", " ".join(self.healthy(**{"still.still_jitter_mm": 0.2})))

    def test_slow_or_uneven_reports_point_at_i2c(self):
        self.assertIn("I2C", " ".join(self.healthy(**{"move.report_rate_hz": 80.0})))
        self.assertIn("I2C", " ".join(self.healthy(**{"move.frame_interval_p95_ms": 20.0})))

    def test_missing_palm_flag_is_reported(self):
        self.assertIn("palm", " ".join(self.healthy(**{"palm.palm_touches": 0})).lower())

    def test_phase_without_touches_says_so(self):
        text = " ".join(self.healthy(**{"still.contact_frames": 0}))
        self.assertIn("still", text)
        self.assertIn("no touch", text)


if __name__ == "__main__":
    unittest.main()
