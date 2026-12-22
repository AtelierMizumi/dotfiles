"""Text on a lit fill (accent gradient, danger, warning, series) must use an ink picked for that fill.

`colBorder` is the outline colour and is dark in both modes, but in light mode the palette tool darkens the accents
too, so text in `colBorder` on a lit key was nearly invisible (1.2:1). ThemeSet has `litInk` / `litInkSoft()` for the
accent gradient and `inkOn(fill)` / `inkOnSoft(fill, alpha)` for any other fill. `colBorder` is left for outlines,
shadows, dots and tints, and for the few inks on a plain surface listed below.
"""

import re
import unittest
from pathlib import Path

SHELL = Path(__file__).resolve().parent.parent / "quickshell/.config/quickshell/mizu"
THEME = SHELL / "modules/common/ThemeSet.qml"

# Not ink: outlines, shadows, faint tints, glows on a plain surface, text over the wallpaper picture.
NOT_INK = re.compile(
    r"border\.color|borderColor|lineColor|outlineColor|rimColor|dotColor|\bglow\b"
    r"|colBorder\.b, 0\.[0-3]\d*\)"
    r"|mt\.dark \? .*mt\.accentMint\)? : mt\.colBorder"
    r"|dark(?:Left|Right) \? mt\.onPicture|bannerDark(?:Left|Right) \?"
)

# (file, how many such lines, why colBorder is right there)
ALLOWED = {
    "modules/common/widgets/NumberPlate.qml": (1, "numeral fill inside its own white ring"),
    "modules/common/widgets/ShellBadge.qml": (1, "outline around a white glyph"),
    "modules/common/widgets/PhoneBackdrop.qml": (0, ""),
    "modules/mizu/launcher/AppPlaceholder.qml": (1, "outline around a white letter"),
    "modules/mizu/launcher/WebCard.qml": (1, "one of the search engines' badge fills"),
    "modules/mizu/bar/BarTip.qml": (1, "the tooltip's background"),
    "modules/mizu/bar/ScrollHint.qml": (1, "the dot's background"),
    "modules/mizu/desktopWidgets/ClockWidget.qml": (2, "the outline ring behind a digit"),
    "modules/mizu/desktopWidgets/UserCardWidget.qml": (1, "a decorative diamond's fill"),
    "modules/mizu/notificationPopup/NotificationPopupCard.qml": (1, "the card's shadow, dots, cut and border"),
    "modules/mizu/settings/SettingsFace.qml": (1, "icon on the colBg diamond"),
    "modules/mizu/settings/SectionCard.qml": (1, "icon on the colBg diamond"),
}


def leftover_lines():
    found = {}
    for path in sorted(SHELL.rglob("*.qml")):
        if path == THEME:
            continue
        for number, line in enumerate(path.read_text().splitlines(), 1):
            code = line.split("//")[0]
            if "colBorder" in code and not NOT_INK.search(code):
                found.setdefault(str(path.relative_to(SHELL)), []).append(f"{number}: {code.strip()}")
    return found


class LitInkTest(unittest.TestCase):
    def test_the_theme_offers_the_lit_inks(self):
        theme = THEME.read_text()
        self.assertRegex(theme, r"readonly property color litInk: inkOn\(\[accentCyan, accentMint\]\)")
        for name in ("inkOn", "inkOnSoft", "litInkSoft"):
            self.assertRegex(theme, rf"function {name}\(")

    def test_fills_reach_the_math_as_colors(self):
        # Tokens.series holds "#rrggbb" strings; a string has no r / g / b.
        self.assertRegex(THEME.read_text(), r"Qt\.color\(")

    def test_the_outline_color_is_not_used_as_ink_on_a_fill(self):
        wrong = []
        for rel, lines in leftover_lines().items():
            if len(lines) != ALLOWED.get(rel, (0, ""))[0]:
                wrong.append(rel + "\n    " + "\n    ".join(lines))
        self.assertEqual(wrong, [], "use mt.litInk or mt.inkOn(fill):\n" + "\n".join(wrong))

    def test_the_accent_ink_is_not_used_on_a_danger_fill(self):
        # textWhite is made for the accent only; on a red plate it was never checked.
        offenders = []
        for path in sorted(SHELL.rglob("*.qml")):
            for number, line in enumerate(path.read_text().splitlines(), 1):
                if re.search(r"(failed|tierIdx === 5|tier === 4) \? mt\.textWhite", line):
                    offenders.append(f"{path.relative_to(SHELL)}:{number}")
        self.assertEqual(offenders, [])


if __name__ == "__main__":
    unittest.main()
