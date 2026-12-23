"""GrowPanel, really running: opened, sent to another button on the way, closed. Drawn on the CPU and off-screen."""

import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FRAME = re.compile(r"GROW (\d+) (\S+) (\S+) (\S+) (\S+)")


@unittest.skipUnless(shutil.which("kwin_wayland") and shutil.which("quickshell") and shutil.which("dbus-run-session"),
                     "needs kwin_wayland, quickshell and dbus-run-session")
class GrowPanelTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with tempfile.TemporaryDirectory() as tmp:
            log = Path(tmp) / "qs.log"
            run = subprocess.run(
                ["bash", str(ROOT / "scripts/dev/glass-gallery.sh"), f"{tmp}/out.png", "1", "grow"], capture_output=True, text=True,
                timeout=60, env={"PATH": "/usr/bin:/bin", "HOME": tmp, "GALLERY_LOG": str(log)})
            if run.returncode != 0:
                raise unittest.SkipTest("the off-screen session did not start: " + run.stderr[-300:])
            cls.lines = [line.split("GROW", 1)[1].strip() for line in log.read_text(errors="replace").splitlines() if "GROW" in line]
        cls.steps = {}
        step = None
        for line in cls.lines:
            m = FRAME.match("GROW " + line)
            if m:
                cls.steps.setdefault(step, []).append([float(v) for v in m.groups()])
            else:
                step = line

    def test_it_starts_at_the_button(self):
        self.assertEqual(self.steps["open"][0][1:], [900, 300, 78, 78])

    def test_sent_elsewhere_it_goes_on_from_where_it_is(self):
        before, after = self.steps["open"][-1], self.steps["move"][0]
        self.assertGreater(before[1], 510, "the move came too late to test anything")
        for a, b in zip(before[1:], after[1:]):
            self.assertLess(abs(a - b), 80, f"a jump from {before} to {after}")

    def test_it_rests_at_whole_pixels_beside_the_second_button(self):
        self.assertEqual(self.steps["move"][-1][1:], [504, 430, 356, 330])

    def test_the_spring_passes_the_end_by_a_few_percent_only(self):
        self.assertLess(max(f[3] for f in self.steps["move"]), 356 * 1.03)

    def test_it_closes_into_the_second_button(self):
        last = self.steps["rest"][-1]
        self.assertLess(last[3], 200)
        self.assertGreater(last[1], 700)
        self.assertEqual(self.lines[-1], "closed")


if __name__ == "__main__":
    unittest.main()
