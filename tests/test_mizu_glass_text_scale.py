"""Native-rendered glyphs are rasterised for one pixel per pixel. The OnePlus phone window draws its display and its
sideways Settings at a fractional scale (kUp, kWide * 420 / 760) and into 3D textures, where native glyphs are resampled
and their edges break up into stray pixels. That window says so with `scaledText`, and the glass text then uses Qt's
own rendering, which stays clean at any scale."""

import re
import unittest
from pathlib import Path

MIZU = Path(__file__).resolve().parent.parent / "quickshell/.config/quickshell/mizu"
GLASS = MIZU / "modules/common/glass"


class GlassTextScaleTest(unittest.TestCase):
    def test_phone_window_says_its_text_is_scaled(self):
        src = (MIZU / "modules/mizu/oneplus/OnePlusWindow.qml").read_text()
        self.assertRegex(src, r"(?m)^\s*readonly property bool scaledText: true\b")

    def test_every_native_text_in_glass_steps_aside_in_a_scaled_window(self):
        for name in ("GlassText.qml", "GlassIcon.qml", "GlassField.qml"):
            src = (GLASS / name).read_text()
            self.assertIn("import Quickshell", src, name)
            for line in re.findall(r"(?m)^\s*renderType:.*$", src):
                if "NativeRendering" in line:
                    self.assertIn("scaledText", line, f"{name}: {line.strip()}")


if __name__ == "__main__":
    unittest.main()
