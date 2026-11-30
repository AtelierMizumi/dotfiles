"""The display phone (Super+P): DisplayPhone.qml is the corner phone, DisplayFace.qml its screen. The shell must build
the phone with properties it declares, MizuIpc must expose `display`, Super+P must reach it through shell-ipc, and the
face must run only the four modes niri-display-mode knows.
"""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SHELL = ROOT / "quickshell/.config/quickshell/mizu"
PHONE = (SHELL / "modules/mizu/display/DisplayPhone.qml").read_text()
FACE = (SHELL / "modules/mizu/display/DisplayFace.qml").read_text()
MODES = ("pc", "extend", "mirror", "second")
ENTRY_POINTS = ("function openOn(", "function close()", "function toggleOn(", "property bool open",
                "property var quickPanel", "property var launcher")


class DisplayPhoneTest(unittest.TestCase):
    def test_the_entry_points_the_shell_calls_remain(self):
        self.assertEqual([e for e in ENTRY_POINTS if e not in PHONE], [])

    def test_every_dot_call_names_an_id_declared_in_the_file(self):
        declared = set(re.findall(r"\bid:\s*(\w+)", PHONE))
        used = set(re.findall(r"\b(win|face|catcher|clock|enterAnim|exitAnim|exitDelay|focusTimer)\.", PHONE))
        self.assertEqual(used - declared, set())

    def test_the_shell_builds_it_with_properties_it_declares(self):
        shell = (SHELL / "shell.qml").read_text()
        block = shell[shell.index("DisplayPhone {"):]
        block = block[:block.index("}")]
        given = [g for g in re.findall(r"^\s+(\w+):", block, flags=re.M) if g != "id"]
        self.assertTrue(given, "shell.qml gives the display phone nothing")
        for name in given:
            self.assertRegex(PHONE, r"property (?:var|real|bool|string|int) " + name + r"\b")

    def test_only_one_phone_is_up_at_a_time(self):
        shell = (SHELL / "shell.qml").read_text()
        self.assertIn("displayPhone.close()", shell)
        self.assertIn("quickPanel.close()", PHONE)
        self.assertIn("launcher.close()", PHONE)

    def test_ipc_exposes_display(self):
        ipc = (SHELL / "services/MizuIpc.qml").read_text()
        self.assertRegex(ipc, r"function display\(\): void")

    def test_the_face_offers_exactly_the_modes_the_script_knows(self):
        offered = set(re.findall(r'mode:\s*"(\w+)"', FACE))
        self.assertEqual(offered, set(MODES))
        script = (ROOT / "niri/.config/niri/scripts/niri-display-mode").read_text()
        self.assertIn("pc | extend | second | mirror", script)

    def test_the_keybind_goes_through_shell_ipc(self):
        config = (ROOT / "niri/.config/niri/config.kdl").read_text()
        self.assertRegex(config, r'Mod\+P [^\n]*shell-ipc display')


if __name__ == "__main__":
    unittest.main()
