"""The panels beside the phone (modules/mizu/oneplus/SidePanel.qml and panels/): one for every tile, nothing lost of the
dialogs they replace, and the rules about size and processes.

Design: docs/superpowers/specs/2026-12-23-mizu-v3-design.md
"""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SHELL = ROOT / "quickshell/.config/quickshell/mizu"
ONE = SHELL / "modules/mizu/oneplus"
PANELS = ONE / "panels"
MEMBER = re.compile(r"\b(?:property\s+(?:alias|[\w<>.]+)|function|signal)\s+(\w+)")


def code(path):
    return re.sub(r"(?m)(^|\s)//.*$", "", path.read_text(encoding="utf-8"))


class SidePanelTest(unittest.TestCase):
    def test_every_tile_has_a_panel(self):
        ids = re.findall(r'\{ id: "(\w+)"', (ONE / "TileCatalog.js").read_text(encoding="utf-8")) + ["wifi", "bluetooth"]
        self.assertEqual(len(ids), 14)
        table = code(ONE / "SidePanel.qml")
        for name in ids:
            self.assertRegex(table, rf"\b{name}: {name}Page\b")
            found = re.search(rf"Component \{{ id: {name}Page; (\w+) \{{ phone: root\.phone; side: root; how:", table)
            self.assertIsNotNone(found, name)
            self.assertTrue((PANELS / f"{found.group(1)}.qml").is_file(), name)

    def test_nothing_is_loaded_by_a_path(self):
        # Quickshell knows a folder's files only when something imports it: every panel opened empty (2026-12-23).
        for path in sorted((SHELL / "modules").rglob("*.qml")):
            self.assertNotRegex(code(path), r"setSource\(\s*\"|Loader \{[^}]*source: \"[^\"]*\.qml", str(path.relative_to(SHELL)))
        self.assertIn('import "panels"', code(ONE / "SidePanel.qml"))

    def test_it_grows_out_of_the_tile(self):
        src = code(ONE / "SidePanel.qml")
        self.assertIn("GrowPanel {", src)
        self.assertIn("GrowMath.beside(", src)

    def test_the_panels_start_no_process(self):
        for path in PANELS.glob("*.qml"):
            src = code(path)
            for word in ("Process", "execDetached", "Quickshell.Io"):
                self.assertNotIn(word, src, f"{path.name}: this belongs in a service")

    def test_every_panel_is_a_side_page(self):
        for path in PANELS.glob("*Panel.qml"):
            self.assertRegex(code(path), r"\nSidePage \{", path.name)
        page = code(PANELS / "SidePage.qml")
        self.assertIn("required property var phone", page)
        self.assertRegex(page, r"\bwidth: 316\b")

    def test_text_from_outside_is_plain(self):
        # GlassText, GlassRow and Slot are plain by themselves; a bare Text would not be.
        for path in PANELS.glob("*.qml"):
            for block in re.findall(r"\bText \{[^}]*\}", code(path)):
                self.assertIn("Text.PlainText", block, path.name)

    def test_a_list_keeps_its_height_when_its_data_changes(self):
        src = code(PANELS / "SideList.qml")
        self.assertNotRegex(src, r"\n    (implicitHeight|height):[^\n]*(count|keys|contentHeight|childrenRect)")

    def test_every_member_the_panels_use_exists(self):
        owners = {"source": "services/QuickSource.qml", "VpnService": "services/VpnService.qml", "EqService": "services/EqService.qml",
                  "InputMethodService": "services/InputMethodService.qml", "DisplayModeService": "services/DisplayModeService.qml",
                  "WaydroidService": "services/WaydroidService.qml", "QuietTimer": "services/QuietTimer.qml", "L2dService": "services/L2dService.qml",
                  "PhoneLinkService": "services/PhoneLinkService.qml"}
        missing = []
        for path in PANELS.glob("*.qml"):
            src = code(path)
            for owner, home in owners.items():
                known = set(MEMBER.findall((SHELL / home).read_text(encoding="utf-8")))
                missing += [f"{path.name}: {owner}.{n}" for n in re.findall(rf"\b{owner}\.(\w+)", src) if n not in known]
        self.assertEqual(missing, [])


class WindowTest(unittest.TestCase):
    def setUp(self):
        self.window = code(ONE / "OnePlusWindow.qml")

    def test_only_an_open_panel_asks_for_blur(self):
        self.assertRegex(self.window, r"BackgroundEffect\.blurRegion: \w+\.shown \? \w+\.pane\.blurRegion : null")

    def test_escape_and_turning_close_the_panel_first(self):
        back = self.window.split("function stepBack()", 1)[1].split("\n    }\n", 1)[0]
        self.assertLess(back.index("side.hide()"), back.index("faceFront()"))
        self.assertRegex(self.window, r"onTurnedChanged: [^\n]*side\.hide\(\)")

    def test_the_old_dialogs_are_gone(self):
        self.assertFalse((ONE / "OnePlusDialogs.qml").exists())
        for name in ("NetworkDialog", "BluetoothDialog", "VolumeMixerDialog", "NightLightDialog", "QuickPanelDialogs"):
            self.assertFalse((SHELL / f"modules/mizu/quickPanel/{name}.qml").exists(), name)

    def test_the_phone_comes_back_when_its_monitor_goes(self):
        phone = code(ONE / "OnePlusPhone.qml")
        changed = phone.split("function onScreensChanged()", 1)[1].split("\n        }\n", 1)[0]
        self.assertIn("comeBack", changed)
        self.assertIn("P.landing(", phone)


class NothingLostTest(unittest.TestCase):
    """What the old dialogs could do (their tests, test_mizu_oneplus_dialogs.py, asked for the same)."""

    def panel(self, name):
        return code(PANELS / f"{name}Panel.qml")

    def test_wifi(self):
        src = self.panel("Wifi")
        for part in ("source.toggleNetwork()", "source.scanWifi(true, true)", "source.connectWifi(", "source.disconnectWifi(",
                     "source.openNetworkSettings()", "source.wifiConnectError", "source.wifiConnectingSsid", "secret: true", "side.copy(", "searched"):
            self.assertIn(part, src)
        self.assertIn("TextInput.Password", code(PANELS / "SideField.qml"))
        self.assertIn("revealed", code(PANELS / "SideField.qml"), "the password can be shown")

    def test_bluetooth(self):
        src = self.panel("Bluetooth")
        for part in ("source.toggleBluetooth()", "source.scanBluetooth(true)", "source.connectBluetoothDevice(", "source.disconnectBluetoothDevice(",
                     "source.openBluetoothSettings()", "source.bluetoothConnectError", "battery", "side.copy("):
            self.assertIn(part, src)

    def test_sound_and_mic(self):
        for name, parts in (("Sound", ("setSpeakerVolume(", "toggleSpeaker()", "EqService.use(", 'kind: "sink-input"')),
                            ("Mic", ("setMicrophoneVolume(", "toggleMicrophone()", "setDefaultSource(", 'kind: "source-output"'))):
            for part in parts:
                self.assertIn(part, self.panel(name))
        apps = code(PANELS / "AppVolumes.qml")
        for part in ("setStreamVolume(", "setStreamMuted(", "speakerStreams", "microphoneStreams"):
            self.assertIn(part, apps)

    def test_eyes(self):
        src = self.panel("Eyes")
        for part in ("source.toggleNightLight()", "source.setNightLightTemperature(", "source.setNightLightAuto(", "source.setNightLightSchedule(",
                     "3000", "4000", "4800", "nightLightMinKelvin", "nightLightMaxKelvin", '"theme.mode"'):
            self.assertIn(part, src)

    def test_stopping_android_asks_first(self):
        src = self.panel("Waydroid")
        self.assertEqual(src.count("WaydroidService.stop()"), 1)
        stop = src.split("WaydroidService.stop()", 1)[0].rsplit("function", 1)[1]
        self.assertIn("if (!asking)", stop)
        self.assertRegex(src, r"interval: 5000")
        self.assertIn("WaydroidService.windows", src, "it names what will close")


if __name__ == "__main__":
    unittest.main()
