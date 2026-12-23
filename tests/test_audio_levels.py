#!/usr/bin/env python3
"""Unit tests for the PipeWire FFT 3-band audio level helper."""

import importlib.util
import math
import unittest
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "quickshell/.config/quickshell/mizu/scripts/audio/audio-levels.py"


def load_module():
    spec = importlib.util.spec_from_file_location("audio_levels", SCRIPT)
    if spec is None or spec.loader is None:
        raise ImportError(f"Cannot load {SCRIPT}")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def sine(freq_hz: float, amp: float = 0.5, n: int = 1600, sr: int = 48000) -> np.ndarray:
    t = np.arange(n, dtype=np.float32) / float(sr)
    return (amp * np.sin(2.0 * math.pi * freq_hz * t)).astype(np.float32)


class TestAudioLevels(unittest.TestCase):
    def setUp(self):
        self.mod = load_module()

    def test_silence_returns_zeros(self):
        z = np.zeros(1600, dtype=np.float32)
        self.assertEqual(self.mod.compute_bands(z), (0.0, 0.0, 0.0))

    def test_bass_sine_dominates_bass_band(self):
        b, m, t = self.mod.compute_bands(sine(80.0, 0.6))
        self.assertGreater(b, 0.3)
        self.assertGreater(b, m * 2.0)
        self.assertGreater(b, t * 2.0)

    def test_mid_sine_dominates_mid_band(self):
        b, m, t = self.mod.compute_bands(sine(800.0, 0.6))
        self.assertGreater(m, 0.3)
        self.assertGreater(m, b * 2.0)
        self.assertGreater(m, t * 2.0)

    def test_treble_sine_dominates_treble_band(self):
        b, m, t = self.mod.compute_bands(sine(5000.0, 0.6))
        self.assertGreater(t, 0.3)
        self.assertGreater(t, b * 2.0)
        self.assertGreater(t, m * 2.0)

    def test_values_are_clamped_to_unit_interval(self):
        b, m, t = self.mod.compute_bands(sine(80.0, 5.0))
        for v in (b, m, t):
            self.assertGreaterEqual(v, 0.0)
            self.assertLessEqual(v, 1.0)


if __name__ == "__main__":
    unittest.main()
