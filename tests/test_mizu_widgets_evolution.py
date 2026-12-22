"""Tests for Phase C desktop widget evolution: ColorOS 17 WidgetGlassCard and zero idle churn."""

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SHELL = ROOT / "quickshell/.config/quickshell/mizu"
DW = SHELL / "modules/mizu/desktopWidgets"


class DesktopWidgetsEvolutionTest(unittest.TestCase):
    def test_widget_glass_card_exists(self):
        path = DW / "WidgetGlassCard.qml"
        self.assertTrue(path.is_file(), "WidgetGlassCard.qml must exist")
        src = path.read_text(encoding="utf-8")
        self.assertIn("radius:", src)
        self.assertIn("mt.dark", src)

    def test_primary_cards_use_widget_glass_card(self):
        for name in (
            "ClockWidget.qml",
            "WeatherCardWidget.qml",
            "CalendarCardWidget.qml",
            "TodoWidget.qml",
            "UserCardWidget.qml",
        ):
            src = (DW / name).read_text(encoding="utf-8")
            self.assertIn("WidgetGlassCard", src, f"{name} should use WidgetGlassCard")

    def test_infinite_animations_are_gated_on_loading(self):
        src = (DW / "WeatherCardWidget.qml").read_text(encoding="utf-8")
        self.assertIn("running: wx.loading", src)


if __name__ == "__main__":
    unittest.main()
