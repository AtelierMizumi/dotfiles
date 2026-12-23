"""QML says nothing when a name of the shared look does not exist: the value is undefined and the item keeps its default (a
white field under white text, a switch that is not drawn). So the names are checked here."""

import re
import unittest
from pathlib import Path

SHELL = Path(__file__).resolve().parent.parent / "quickshell/.config/quickshell/mizu"
LOOKS = {"Glass": "modules/common/glass/Glass.qml", "OneLook": "modules/mizu/oneplus/OneLook.qml"}


def sources():
    for path in sorted(SHELL.rglob("*.qml")):
        yield path.relative_to(SHELL), path.read_text(encoding="utf-8")


class GlassNamesTest(unittest.TestCase):
    def test_every_name_of_the_look_exists(self):
        missing = []
        for look, home in LOOKS.items():
            text = (SHELL / home).read_text(encoding="utf-8")
            known = set(re.findall(r"(?:property [\w<>]+|function) (\w+)", text))
            for name, source in sources():
                missing += [f"{name}: {look}.{used}" for used in set(re.findall(rf"\b{look}\.(\w+)", source)) - known]
        self.assertEqual(missing, [])

    def test_every_row_is_of_a_kind_there_is(self):
        text = (SHELL / "modules/common/glass/GlassRow.qml").read_text(encoding="utf-8")
        kinds = set(re.findall(r'"(\w+)"', re.search(r"`kind`:.*", text).group(0)))
        self.assertEqual(kinds, {"choice", "switch", "action", "info"})
        wrong = []
        for name, source in sources():
            for block in re.findall(r"GlassRow \{(.*?)\n    \}|GlassRow \{([^\n]*)\}", source, re.S):
                for kind in re.findall(r'\bkind: "(\w+)"', "".join(block)):
                    if kind not in kinds:
                        wrong.append(f"{name}: {kind}")
        self.assertEqual(wrong, [])


if __name__ == "__main__":
    unittest.main()
