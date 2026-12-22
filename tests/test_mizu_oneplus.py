"""The OnePlus phone (modules/mizu/oneplus): it stays behind its setting, and keeps the rules its prototype taught.

Design: docs/superpowers/specs/2026-12-22-oneplus-phone-design.md
"""

import re
import unittest
from pathlib import Path

SHELL = Path(__file__).resolve().parent.parent / "quickshell/.config/quickshell/mizu"
ONE = SHELL / "modules/mizu/oneplus"
MEMBER = re.compile(r"\b(?:property\s+(?:alias|[\w<>.]+)|function|signal)\s+(\w+)")


def read(path):
    return (SHELL / path).read_text(encoding="utf-8")


def code(path):
    """The file without its comments."""
    return re.sub(r"//.*", "", read(path))


class SwitchTest(unittest.TestCase):
    def test_the_classic_phone_is_the_default(self):
        self.assertRegex(read("services/SettingsService.qml"), r'"phone\.model":\s*"classic"')

    def test_the_settings_page_offers_both(self):
        page = read("modules/mizu/settings/SettingsPageQuick.qml")
        self.assertIn('SettingsService.set("phone.model"', page)
        for choice in ("classic", "oneplus"):
            self.assertIn(f'id: "{choice}"', page)

    def test_the_shell_hands_it_over_only_when_chosen(self):
        shell = read("shell.qml")
        self.assertRegex(shell, r'readonly property bool onePlus: SettingsService\.get\("phone\.model"\) === "oneplus"')
        self.assertRegex(shell, r"successor: shellRoot\.onePlus \? onePhone : null")

    def test_the_old_entry_points_lead_to_it(self):
        panel = read("modules/mizu/quickPanel/QuickPanel.qml")
        for name in ("showOn", "toggleOn", "openAppsOn", "toggleAppsOn"):
            body = panel.split(f"function {name}(", 1)[1][:260]
            self.assertIn("root.successor", body, f"{name} ignores the chosen phone")
        self.assertIn("root.successor", read("services/MizuIpc.qml").split("function launcher()", 1)[1][:200])

    def test_a_notification_does_not_raise_the_old_phone(self):
        self.assertRegex(read("shell.qml"), r'alertStyle: shellRoot\.onePlus .*"popups"')


class RulesTest(unittest.TestCase):
    def test_the_display_is_never_given_to_a_3d_texture(self):
        window = code("modules/mizu/oneplus/OnePlusWindow.qml")
        self.assertRegex(window, r"ShaderEffectSource\s*\{[^}]*sourceItem: display")
        self.assertNotRegex(window, r"screen:[^;\n]*\bdisplay\b", "Qt stops sending the mouse to such an item")

    def test_the_3d_window_is_never_hidden(self):
        window = code("modules/mizu/oneplus/OnePlusWindow.qml")
        top = window.split("PanelWindow {", 1)[1].split("View3D", 1)[0]
        self.assertNotRegex(top, r"\n    visible:", "Qt Quick 3D aborts when its window is hidden and shown again")
        self.assertIn("WlrLayer.Background", top)

    def test_the_search_field_keeps_the_keyboard_everywhere(self):
        drawer = code("modules/mizu/oneplus/OnePlusDrawer.qml")
        field = drawer.split("id: field", 1)[1].split("OneText {", 1)[0]
        self.assertNotRegex(field, r"\b(enabled|visible):", "typing on the home screen and Escape would stop working")
        use = code("modules/mizu/oneplus/OnePlusDisplay.qml").split("OnePlusDrawer {", 1)[1].split("component", 1)[0]
        self.assertNotRegex(use, r"\b(enabled|visible):")

    def test_text_from_notifications_is_plain(self):
        text = code("modules/mizu/oneplus/OnePlusNotes.qml")
        self.assertGreaterEqual(text.count("Text.PlainText"), 3, "app, title and body")

    def test_every_member_used_on_a_source_exists(self):
        owners = {
            "source": "services/QuickSource.qml",
            "notificationSource": "services/NotificationSource.qml",
            "appSource": "services/AppSource.qml",
            "phone": "modules/mizu/oneplus/OnePlusPhone.qml",
        }
        missing = []
        for path in sorted(ONE.glob("*.qml")):
            text = re.sub(r"//.*", "", path.read_text(encoding="utf-8"))
            for owner, home in owners.items():
                known = set(MEMBER.findall(read(home)))
                for name in re.findall(rf"\bphone\.{owner}\.(\w+)" if owner != "phone" else r"\broot\.phone\.(\w+)", text):
                    if name not in known:
                        missing.append(f"{path.name}: {name} is not in {home}")
        self.assertEqual(missing, [])


if __name__ == "__main__":
    unittest.main()
