"""The desktop widgets: one shared window, small faces, nothing that runs while nothing changes."""

import re
import unittest
from pathlib import Path

SHELL = Path(__file__).resolve().parent.parent / "quickshell/.config/quickshell/mizu"
DW = SHELL / "modules/mizu/desktopWidgets"
SHARED = ("ClockWidget.qml", "WeatherCardWidget.qml", "CalendarCardWidget.qml", "LyricsWidget.qml", "TodoWidget.qml", "UserCardWidget.qml")


def read(name):
    return (DW / name).read_text(encoding="utf-8")


class DesktopWidgetsTest(unittest.TestCase):
    def test_the_new_widgets_share_one_window(self):
        for name in SHARED:
            self.assertRegex(read(name), r"(?m)^DeskCard \{", name)
            self.assertNotIn("PanelWindow", read(name), name)

    def test_the_notes_are_on_the_same_glass(self):
        self.assertIn("GlassPane {", read("StickyNote.qml"))

    def test_what_asks_for_the_keyboard_does_not_lie_over_the_buttons(self):
        # Hover reaches the topmost listener and its parents only: on top, it left every button under it dark.
        for name in ("DeskCard.qml", "StickyNotesWidget.qml"):
            self.assertRegex(read(name), r"KeysOnPoint \{\s*id: keys\s+(//[^\n]*\s+)*(ScaleHost|EditStage) \{", name)

    def test_white_text_is_readable_on_every_note(self):
        glass = (SHELL / "modules/common/glass/Glass.qml").read_text(encoding="utf-8")
        papers = re.findall(r'(\w+): "#(\w{6})"', re.search(r"property var notes: (.*)", glass).group(1))
        names = re.findall(r'id: "(\w+)"', (SHELL / "modules/common/functions/NotesMath.js").read_text(encoding="utf-8"))
        self.assertEqual([name for name, _ in papers], names)
        for name, paper in papers:
            seen = [int(paper[i:i + 2], 16) / 255 for i in (0, 2, 4)]
            r, g, b = (v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4 for v in seen)
            self.assertGreaterEqual(1.05 / (0.2126 * r + 0.7152 * g + 0.0722 * b + 0.05), 4.5, name)

    def test_a_note_only_reaches_for_ids_it_has(self):
        # It asked `root` for its colours, and there is no `root` in it: every note came out without a colour.
        self.assertNotRegex(read("StickyNote.qml"), r"\broot\.")

    def test_the_services_take_the_place_as_the_window_gives_it(self):
        # DeskCard calls setPosition(x, y, screen, scale). The to-do's took the scale as its third.
        for name in ("Clock", "WeatherCard", "CalendarCard", "Todo", "UserCard", "Lyrics"):
            source = (SHELL / f"services/{name}Service.qml").read_text(encoding="utf-8")
            self.assertRegex(source, r"function setPosition\(x, y, \w+, scale\)", name)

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
