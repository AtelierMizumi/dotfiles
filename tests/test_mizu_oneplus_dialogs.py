"""TDD tests for ColorOS 17 Control Centre sub-menu dialogs."""

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SHELL = ROOT / "quickshell/.config/quickshell/mizu"
QP = SHELL / "modules/mizu/quickPanel"
OP = SHELL / "modules/mizu/oneplus"

DIALOG_FILES = (
    "NetworkDialog.qml",
    "BluetoothDialog.qml",
    "VolumeMixerDialog.qml",
    "NightLightDialog.qml",
)


def read(path):
    return path.read_text(encoding="utf-8")


class OnePlusDialogsStyleTest(unittest.TestCase):
    def test_no_sekaipop_border_or_surface_tokens_remain(self):
        forbidden = ("border.width: 3", "mt.pLineShadow", "mt.pSurface", "mt.pLine")
        for name in DIALOG_FILES:
            src = read(QP / name)
            for token in forbidden:
                self.assertNotIn(token, src, f"{name} still uses SekaiPop token {token!r}")

    def test_all_dialogs_use_onelook_frosted_glass(self):
        for name in DIALOG_FILES:
            src = read(QP / name)
            self.assertIn("OneLook", src, name)
            self.assertIn("border.width: 1", src, name)
            self.assertIn("Qt.rgba(", src, name)


class OnePlusDialogsFeaturesTest(unittest.TestCase):
    def test_network_dialog_features(self):
        src = read(QP / "NetworkDialog.qml")
        self.assertIn("property bool networkOn", src)
        self.assertIn("signal toggleRequested()", src)
        self.assertIn("property string searchQuery", src)
        self.assertIn("property bool showPassword", src)
        self.assertIn("wl-copy", src)

    def test_bluetooth_dialog_features(self):
        src = read(QP / "BluetoothDialog.qml")
        self.assertIn("property bool bluetoothOn", src)
        self.assertIn("signal toggleRequested()", src)
        self.assertIn("battery", src)
        self.assertIn("wl-copy", src)

    def test_volume_mixer_dialog_features(self):
        src = read(QP / "VolumeMixerDialog.qml")
        self.assertIn("property real masterVolume", src)
        self.assertIn("property bool masterMuted", src)
        self.assertIn("signal masterVolumeMoved(", src)
        self.assertIn("signal masterMuteToggled()", src)
        self.assertIn("preventStealing: true", src)
        self.assertIn("PanelActivity.touch()", src)

    def test_night_light_dialog_features(self):
        src = read(QP / "NightLightDialog.qml")
        for preset in ("3000", "4000", "4800"):
            self.assertIn(preset, src)
        self.assertIn("minKelvin", src)
        self.assertIn("maxKelvin", src)
        self.assertIn("signal scheduleRequested(", src)

    def test_hosts_wire_master_controls(self):
        op_src = read(OP / "OnePlusDialogs.qml")
        qp_src = read(QP / "QuickPanelDialogs.qml")
        for snippet in (
            "networkOn",
            "bluetoothOn",
            "speakerVolume",
            "microphoneVolume",
            "function networkToggled()",
            "function bluetoothToggled()",
            "function speakerMasterVolumeChanged(",
            "function microphoneMasterVolumeChanged(",
            "function speakerMasterMuteToggled()",
            "function microphoneMasterMuteToggled()",
        ):
            self.assertIn(snippet, op_src, snippet)
        self.assertNotIn("classicPanel: true", op_src)
        for snippet in (
            "networkOn: dialogs.face.networkOn",
            "onToggleRequested: dialogs.face.networkToggled()",
            "bluetoothOn: dialogs.face.bluetoothOn",
            "onToggleRequested: dialogs.face.bluetoothToggled()",
            "masterVolume:",
            "masterMuted:",
            "onMasterVolumeMoved:",
            "onMasterMuteToggled:",
        ):
            self.assertIn(snippet, qp_src, snippet)


if __name__ == "__main__":
    unittest.main()
