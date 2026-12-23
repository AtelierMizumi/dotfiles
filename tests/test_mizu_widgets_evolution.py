"""The desktop widgets: one shared window, small faces, nothing that runs while nothing changes."""

import re
import unittest
from pathlib import Path

SHELL = Path(__file__).resolve().parent.parent / "quickshell/.config/quickshell/mizu"
DW = SHELL / "modules/mizu/desktopWidgets"
SHARED = ("ClockWidget.qml", "WeatherCardWidget.qml", "CalendarCardWidget.qml", "LyricsWidget.qml")


def read(name):
    return (DW / name).read_text(encoding="utf-8")


class DesktopWidgetsTest(unittest.TestCase):
    def test_the_new_widgets_share_one_window(self):
        for name in SHARED:
            self.assertRegex(read(name), r"(?m)^DeskCard \{", name)
            self.assertNotIn("PanelWindow", read(name), name)

    def test_the_others_are_on_the_same_glass(self):
        self.assertIn("GlassPane {", read("WidgetGlassCard.qml"))
        for name in ("TodoWidget.qml", "UserCardWidget.qml"):
            self.assertIn("WidgetGlassCard", read(name), name)

    def test_nothing_runs_with_the_frames(self):
        # The old lyrics drew 30 times a second and the old clock 10 times, for hours.
        for path in [DW / "DeskCard.qml", *(DW / n for n in SHARED), *sorted((DW / "faces").glob("*.qml"))]:
            source = path.read_text(encoding="utf-8")
            self.assertNotRegex(source, r"FrameAnimation|Animation\.Infinite|SystemClock\.Seconds", path.name)
            for interval in re.findall(r"interval: (\d+)[^}]*repeat: true", source):
                self.assertGreaterEqual(int(interval), 250, path.name)

    def test_a_moving_wallpaper_is_not_blurred(self):
        self.assertRegex(read("DeskCard.qml"), r"BackgroundEffect\.blurRegion: win\.glass && !win\.overLive2d")

    def test_no_word_timing_is_made_up(self):
        self.assertRegex(read("faces/LyricRow.qml"), r"byWord: LyricsService\.wordsOn && R\.timed\(root\.line\)")


if __name__ == "__main__":
    unittest.main()
