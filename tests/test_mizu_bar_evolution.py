"""Tests for Phase B bar evolution: BarNotice (Step 3) and SpectrumService/BarDots (Step 4)."""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SHELL = ROOT / "quickshell/.config/quickshell/mizu"
BAR = SHELL / "modules/mizu/bar"


def read(rel):
    return (SHELL / rel).read_text(encoding="utf-8")


class BarNoticeTest(unittest.TestCase):
    def test_notify_style_default_exists(self):
        src = read("services/SettingsService.qml")
        self.assertRegex(src, r'"notify\.style"\s*:\s*"(bar|popup)"')

    def test_bar_notice_component_contract(self):
        path = BAR / "BarNotice.qml"
        self.assertTrue(path.is_file(), "BarNotice.qml must exist")
        src = path.read_text(encoding="utf-8")
        self.assertIn("textFormat: Text.PlainText", src)
        self.assertIn("property bool critical", src)
        self.assertIn("property bool quiet", src)
        self.assertIn("4000", src)
        self.assertIn("signal opened()", src)

    def test_bar_wires_bar_notice(self):
        status = read("modules/mizu/bar/Status_Bar.qml")
        bar = read("modules/mizu/bar/Bar.qml")
        self.assertIn("BarNotice", status)
        self.assertIn("onNoticeOpened", bar)

    def test_shell_suppresses_corner_popups_in_bar_mode(self):
        shell = read("shell.qml")
        self.assertIn('SettingsService.get("notify.style")', shell)
        self.assertIn("popupsSuppressed:", shell)


class SpectrumVisualizerTest(unittest.TestCase):
    def test_spectrum_script_captures_sink_monitor_only(self):
        path = SHELL / "scripts/spectrum.py"
        self.assertTrue(path.is_file(), "scripts/spectrum.py must exist")
        src = path.read_text(encoding="utf-8")
        self.assertIn("stream.capture.sink=true", src)
        self.assertNotIn("stream.capture.mic", src)

    def test_spectrum_service_is_ref_counted_and_sleeps_when_idle_or_locked(self):
        path = SHELL / "services/SpectrumService.qml"
        self.assertTrue(path.is_file(), "SpectrumService.qml must exist")
        src = path.read_text(encoding="utf-8")
        self.assertIn("property int consumers", src)
        self.assertIn("property var bands", src)
        self.assertIn("LockState.locked", src)
        self.assertIn("function acquire()", src)
        self.assertIn("function release()", src)

    def test_bar_dots_exists_and_is_used_in_media_pill(self):
        self.assertTrue((BAR / "BarDots.qml").is_file(), "BarDots.qml must exist")
        media = read("modules/mizu/bar/MediaPill.qml")
        self.assertIn("BarDots", media)


class FluidBarStyleTest(unittest.TestCase):
    def test_bar_style_service_includes_fluid(self):
        src = read("services/BarStyleService.qml")
        self.assertIn('"fluid"', src)

    def test_status_bar_has_fluid_three_island_backdrops(self):
        src = read("modules/mizu/bar/Status_Bar.qml")
        self.assertIn("readonly property bool fluid:", src)
        self.assertIn("FluidIsland", src)
        self.assertIn("Easing.OutBack", src)

    def test_settings_pages_offer_fluid_style(self):
        for page in ("SettingsPageBar.qml", "SettingsPageQuick.qml"):
            src = read(f"modules/mizu/settings/{page}")
            self.assertIn('id: "fluid"', src, page)


if __name__ == "__main__":
    unittest.main()
