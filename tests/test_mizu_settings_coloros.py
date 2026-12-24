"""Tests for ColorOS 17 Settings revamp, context actions, and multi-monitor brightness."""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SHELL = ROOT / "quickshell/.config/quickshell/mizu"
SETTINGS = SHELL / "modules/mizu/settings"


def read(rel):
    return (SHELL / rel).read_text(encoding="utf-8")


class SettingsServiceEnhancementsTest(unittest.TestCase):
    def test_supports_single_key_reset_and_modified_check(self):
        src = read("services/SettingsService.qml")
        self.assertIn("function resetKey(key)", src)
        self.assertIn("function isModified(key)", src)

    def test_defines_control_pinned_and_brightness_sync_defaults(self):
        src = read("services/SettingsService.qml")
        self.assertRegex(src, r'"control\.pinned"\s*:\s*\[\]')
        self.assertRegex(src, r'"display\.syncBrightness"\s*:\s*false')


class SettingsPagesTest(unittest.TestCase):
    """What the pages hold is checked by tests/js/settings-catalog."""

    def test_brightness_is_per_monitor_and_for_all(self):
        src = read("modules/mizu/settings/BlockBrightness.qml")
        self.assertIn("BrightnessService.monitors", src)
        self.assertIn("BrightnessService.setMonitor", src)
        self.assertIn("BrightnessService.setGlobal", src)
        self.assertIn("BrightnessService.redetect", read("modules/mizu/settings/SettingsLinks.qml"))

    def test_a_dangerous_row_asks_first(self):
        row = read("modules/mizu/settings/SetRow.qml")
        self.assertIn("if (root.row.confirm && !asked)", row)
        catalogue = read("modules/mizu/settings/Catalog.js")
        for line in [l for l in catalogue.splitlines() if "danger: true" in l]:
            self.assertIn("confirm: true", line)

    def test_no_settings_file_uses_thick_sekaipop_borders_or_hard_shadows(self):
        for path in sorted(SETTINGS.glob("*.qml")):
            src = path.read_text(encoding="utf-8")
            self.assertNotRegex(src, r"border\.width:\s*[3-9]", f"{path.name} still has thick SekaiPop border")
            self.assertNotIn("pLineShadow", src, f"{path.name} still uses pLineShadow")

    def test_control_centre_turns_pinned_toggles_into_tiles_once(self):
        # v3 (docs/superpowers/specs/2026-12-23-mizu-v3-design.md): no row of pins any more, and no dot matrix.
        src = read("modules/mizu/oneplus/OnePlusControl.qml")
        adopt = src.split("function adoptPins()", 1)[1].split("\n    }\n", 1)[0]
        self.assertIn("SettingsService.loaded", adopt, "a change before the file is read would overwrite it")
        self.assertIn('C.adopt(', adopt)
        self.assertIn('SettingsService.set("control.pinned", [])', adopt)
        for path in (SHELL / "modules/mizu/oneplus").glob("*.qml"):
            self.assertNotIn("BarDots", path.read_text(encoding="utf-8"), path.name)

    def test_settings_show_hide_and_order_the_tiles(self):
        tiles = read("modules/mizu/settings/BlockTiles.qml")
        self.assertIn('SettingsService.set("control.tiles"', tiles)
        for call in ("C.show(", "C.hide(", "C.move("):
            self.assertIn(call, tiles)


if __name__ == "__main__":
    unittest.main()
