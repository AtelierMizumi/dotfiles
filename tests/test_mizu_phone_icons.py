"""Icons inside the OnePlus phone. Its window draws its content scaled, so they need Qt's distance-field text, and that
shows every contour hidden inside a glyph: the variable Material Symbols font at FILL 1 keeps its counters under patches,
which came out as cracks. The phone uses assets/phone-icons/mingcute-fill.ttf instead (scripts/phone/make_icon_font.py)."""

import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MIZU = ROOT / "quickshell/.config/quickshell/mizu"
PHONE = MIZU / "modules/mizu/oneplus"
FONT = MIZU / "assets/phone-icons/mingcute-fill.ttf"
TABLE = MIZU / "modules/common/glass/PhoneIcons.js"

try:
    from fontTools.ttLib import TTFont
except ImportError:
    TTFont = None


def table():
    return json.loads(re.search(r"(?s)var glyphs = (\{.*?\})\s*$", TABLE.read_text()).group(1))


def names_used():
    """Every icon name written after `icon:` or in a GlassIcon/OneKey, in the phone and the Settings it shows."""
    found = {}
    files = [*PHONE.rglob("*.qml"), *PHONE.rglob("*.js"), *(MIZU / "modules/mizu/settings").glob("*.qml"),
             *(MIZU / "modules/common/glass").glob("*.qml")]
    for path in files:
        src = path.read_text()
        spans = re.findall(r"\bicon: ([^,;}\n]*)", src)
        spans += re.findall(r"GlassIcon\s*\{[^}]*?\bname: ([^;}\n]*)", src)
        for span in spans:
            span = re.sub(r"[!=]==? *\"[^\"]*\"", "", span)
            for name in re.findall(r'"([a-z][a-z0-9_]+)"', span):
                found.setdefault(name, path.name)
    catalog = (MIZU / "modules/mizu/settings/Catalog.js").read_text()
    for name in re.findall(r'\bicon: "([a-z0-9_]+)"', catalog):
        found.setdefault(name, "Catalog.js")
    for name in re.findall(r'\b(?:sw|swl|act)\("[^"]*", "([a-z0-9_]+)"', catalog):
        found.setdefault(name, "Catalog.js")
    return found


class PhoneIconsTest(unittest.TestCase):
    def test_every_name_has_a_glyph(self):
        have, used = table(), names_used()
        self.assertGreater(len(used), 60)
        self.assertEqual({n: f for n, f in used.items() if n not in have}, {})

    @unittest.skipIf(TTFont is None, "no fontTools")
    def test_the_table_and_the_font_agree(self):
        cmap = TTFont(FONT).getBestCmap()
        self.assertEqual({ord(c) for c in table().values()}, set(cmap))

    @unittest.skipIf(TTFont is None, "no fontTools")
    def test_no_contour_is_patched_over(self):
        """A counter and the patch over it have the same box and cancel out."""
        glyf = TTFont(FONT)["glyf"]
        for name in glyf.keys():
            coords, ends, _ = glyf[name].getCoordinates(glyf)
            shapes, start = [], 0
            for end in ends:
                p = coords[start:end + 1]
                start = end + 1
                area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(p, [*p[1:], p[0]])) / 2
                xs, ys = zip(*p)
                shapes.append((area, (min(xs), min(ys), max(xs), max(ys))))
            for i, (a, box) in enumerate(shapes):
                for b, other in shapes[i + 1:]:
                    same = all(abs(u - v) <= 3 for u, v in zip(box, other))
                    self.assertFalse(same and a * b < 0, f"{name}: a hidden contour at {box}")

    def test_the_phone_has_no_other_icons(self):
        for path in PHONE.rglob("*.qml"):
            self.assertNotRegex(path.read_text(), r"\bMaterialIcon\b", path.name)

    def test_a_name_without_a_glyph_is_not_drawn_as_a_distance_field(self):
        src = (MIZU / "modules/common/glass/GlassIcon.qml").read_text()
        self.assertRegex(src, r'renderType: scaledText && glyph !== "" \? Text\.QtRendering : Text\.NativeRendering')


if __name__ == "__main__":
    unittest.main()
