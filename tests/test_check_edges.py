"""scripts/dev/check-edges.py: the blur behind a pane must exist, and must not show outside the pane's border."""

import random
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

try:
    from PIL import Image, ImageDraw, ImageFilter
except ImportError:
    Image = None

SCRIPT = Path(__file__).resolve().parent.parent / "scripts/dev/check-edges.py"
BOX = (40, 30, 200, 60, 30)      # x, y, width, height, radius


@unittest.skipUnless(Image, "needs Pillow")
class CheckEdgesTest(unittest.TestCase):
    def setUp(self):
        rng = random.Random(4)
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.plain = Image.new("RGB", (280, 120))
        self.plain.putdata([(rng.randrange(256),) * 3 for _ in range(280 * 120)])
        x, y, w, h, r = BOX
        self.mask = Image.new("L", self.plain.size, 0)
        ImageDraw.Draw(self.mask).rounded_rectangle((x + 1, y + 1, x + w - 2, y + h - 2), r - 1, fill=255)
        blurred = self.plain.filter(ImageFilter.GaussianBlur(8))
        self.pane = Image.composite(blurred, self.plain, self.mask)

    def check(self, pane):
        for name, picture in (("with", pane), ("without", self.plain)):
            picture.save(Path(self.tmp.name) / f"{name}.png")
        run = subprocess.run([sys.executable, "-B", str(SCRIPT), f"{self.tmp.name}/with.png", f"{self.tmp.name}/without.png",
                              *map(str, BOX)], capture_output=True, text=True)
        return run.returncode, run.stdout + run.stderr

    def test_a_clean_pane_passes(self):
        code, out = self.check(self.pane)
        self.assertEqual(code, 0, out)

    def test_one_stray_pixel_in_a_corner_fails(self):
        x, y = BOX[0] + 3, BOX[1] + 3
        r, g, b = self.pane.getpixel((x, y))
        self.pane.putpixel((x, y), ((r + 90) % 256, g, b))
        code, out = self.check(self.pane)
        self.assertEqual(code, 1)
        self.assertIn("outside", out)

    def test_a_pane_without_blur_fails(self):
        code, out = self.check(self.plain)
        self.assertEqual(code, 1)
        self.assertIn("not blurred", out)


if __name__ == "__main__":
    unittest.main()
