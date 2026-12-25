"""The rules of the v3 design, for every file that has moved to the shared glass (docs/superpowers/specs/2026-12-23-…).

Each track adds its finished files to V3_FILES; from then on they cannot fall back."""

import re
import unittest
from pathlib import Path

SHELL = Path(__file__).resolve().parent.parent / "quickshell/.config/quickshell/mizu"
V3_FILES = [
    "modules/common/glass",
    "modules/mizu/bar/glass",
    "modules/mizu/desktopWidgets/faces",
    "modules/mizu/desktopWidgets/DeskCard.qml",
    "modules/mizu/desktopWidgets/ClockWidget.qml",
    "modules/mizu/desktopWidgets/WeatherCardWidget.qml",
    "modules/mizu/desktopWidgets/CalendarCardWidget.qml",
    "modules/mizu/desktopWidgets/TodoWidget.qml",
    "modules/mizu/desktopWidgets/UserCardWidget.qml",
    "modules/mizu/desktopWidgets/StickyNote.qml",
    "modules/mizu/desktopWidgets/DiscWidget.qml",
    "modules/mizu/desktopWidgets/SkyWidget.qml",
    "modules/mizu/desktopWidgets/PhotoWidget.qml",
    "modules/mizu/desktopWidgets/StickyNotesWidget.qml",
    "modules/mizu/launcher",
    "modules/mizu/phone/PhoneCard.qml",
    "modules/mizu/phone/PhoneKey.qml",
    "modules/mizu/phone/PhonePlate.qml",
    "modules/mizu/oneplus/OnePlusDrawer.qml",
    "modules/mizu/notificationPopup",
    "modules/mizu/onScreenDisplay",
    "modules/mizu/polkit",
    "modules/mizu/lock/LockGlass.qml",
    "modules/mizu/lock/LockRing.qml",
    "modules/mizu/settings/SettingsView.qml",
    "modules/mizu/settings/SettingsLinks.qml",
    "modules/mizu/settings/SetRow.qml",
    "modules/mizu/settings/SetOptions.qml",
    "modules/mizu/settings/BlockPanels.qml",
    "modules/mizu/settings/BlockBrightness.qml",
    "modules/mizu/settings/BlockScreens.qml",
    "modules/mizu/settings/BlockPictures.qml",
    "modules/mizu/settings/BlockWallpapers.qml",
    "modules/mizu/settings/BlockPalette.qml",
    "modules/mizu/settings/BlockWidgets.qml",
    "modules/mizu/settings/BlockMotion.qml",
    "modules/mizu/settings/BlockModels.qml",
    "modules/mizu/settings/BlockAbout.qml",
    "modules/mizu/settings/BlockTiles.qml",
]
# The keyboard's focus ring is a plain outline on purpose.
BORDER_ALLOWED = {"modules/common/glass/FocusMark.qml"}


def v3_files():
    for entry in V3_FILES:
        path = SHELL / entry
        if not path.exists():
            raise AssertionError(f"V3_FILES names {entry}, which does not exist")
        yield from sorted(path.rglob("*.qml")) if path.is_dir() else [path]


def code(path):
    return "\n".join(line.split("//")[0] if "://" not in line else line for line in path.read_text(encoding="utf-8").splitlines())


class GlassRulesTest(unittest.TestCase):
    def check(self, pattern, why, allowed=()):
        found = []
        for path in v3_files():
            name = str(path.relative_to(SHELL))
            if name in allowed:
                continue
            for number, line in enumerate(code(path).splitlines(), 1):
                if re.search(pattern, line):
                    found.append(f"{name}:{number}: {line.strip()[:110]}")
        self.assertEqual(found, [], why)

    def test_one_surface(self):
        self.check(r"\bborder\s*(\.|\{)", "borders are drawn by GlassPane only", BORDER_ALLOWED)

    def test_boxes_do_not_animate_after_their_content(self):
        self.check(r"Behavior on (width|height|implicitWidth|implicitHeight)\b", "sizes change through GrowPanel only")

    def test_one_spring(self):
        self.check(r"overshoot[:=\s]+(?!Glass\.(?:overshoot|bounce)\b)[\w.]", "use Glass.overshoot or Glass.bounce", {"modules/common/glass/Glass.qml"})

    def test_a_spring_names_its_overshoot(self):
        # OutBack without one overshoots by 10 %.
        for path in v3_files():
            text = code(path)
            if "OutBack" in text:
                self.assertRegex(text, r"Glass\.(overshoot|bounce)", path.name)

    def test_the_old_theme_is_gone(self):
        self.check(r"\bmt\.|ScrapbookTheme|Theme\.of\((?!.*wheelPx)|MaterialIcon\b", "colours, type and icons come from Glass")

    def test_shaders_and_pictures_a_file_names_exist(self):
        for path in SHELL.rglob("*.qml"):
            self.assertNotIn("Directories.shader(", code(path), f"{path.name}: the shell has no shaders folder")

    def test_icons_are_not_drawn_too_small(self):
        self.check(r"GlassIcon\s*\{[^}]*\bsize:\s*(1[0-35-9]|\d)\b", "below 20 px only the 14 px expand mark is allowed")


if __name__ == "__main__":
    unittest.main()
