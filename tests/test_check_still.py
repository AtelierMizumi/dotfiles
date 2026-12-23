"""scripts/dev/check-still.py: a box that follows its data is found, however small the step."""

import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent.parent / "scripts/dev/check-still.py"


class CheckStillTest(unittest.TestCase):
    def run_on(self, *samples):
        with tempfile.NamedTemporaryFile("w", suffix=".jsonl") as handle:
            for rects in samples:
                handle.write(json.dumps([{"screen": "A", "rects": rects}]) + "\n")
            handle.flush()
            run = subprocess.run([sys.executable, "-B", str(SCRIPT), handle.name], capture_output=True, text=True)
        return run.returncode, run.stdout

    def test_still(self):
        code, out = self.run_on(*[{"right": [1276, 10, 632, 42]}] * 5)
        self.assertEqual(code, 0, out)

    def test_half_a_pixel_is_a_move(self):
        code, out = self.run_on({"right": [1276, 10, 632, 42]}, {"right": [1276.5, 10, 631.5, 42]})
        self.assertEqual(code, 1)
        self.assertIn("A/right", out)

    def test_something_that_comes_or_goes_is_a_move(self):
        self.assertEqual(self.run_on({"a": [0, 0, 1, 1]}, {"a": [0, 0, 1, 1], "b": [0, 0, 1, 1]})[0], 1)
        self.assertEqual(self.run_on({"a": [0, 0, 1, 1], "b": [0, 0, 1, 1]}, {"a": [0, 0, 1, 1]})[0], 1)

    def test_one_sample_proves_nothing(self):
        self.assertEqual(self.run_on({"a": [0, 0, 1, 1]})[0], 2)


if __name__ == "__main__":
    unittest.main()
