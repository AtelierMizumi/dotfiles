"""Structural and contract tests for QuickPanelFace and its extracted sub-components."""

import re
import unittest
from pathlib import Path

SHELL = Path(__file__).resolve().parent.parent / "quickshell/.config/quickshell/mizu"
QP_DIR = SHELL / "modules/mizu/quickPanel"


class QuickPanelFaceStructureTest(unittest.TestCase):
    def test_quick_panel_face_preserves_public_facade_and_size_limit(self):
        face = QP_DIR / "QuickPanelFace.qml"
        content = face.read_text(encoding="utf-8")
        lines = content.splitlines()
        self.assertLessEqual(len(lines), 650, f"QuickPanelFace.qml has {len(lines)} lines (limit 650)")
        required = (
            "property bool l2dOn",
            "signal l2dToggled()",
            "property bool powerMenuOpen",
            "property bool networkDialogOpen",
            "property bool bluetoothDialogOpen",
            "property bool nightLightDialogOpen",
            "property string audioDialogKind",
            "function closeDialogs()",
            "function togglePowerMenu()",
        )
        missing = [item for item in required if item not in content]
        self.assertEqual(missing, [], f"Missing public API in QuickPanelFace.qml: {missing}")

    def test_extracted_face_subcomponents_exist_and_stay_focused(self):
        expected = (
            "QuickPanelFaceKey.qml",
            "QuickPanelBanner.qml",
            "QuickPanelHeader.qml",
            "QuickPanelToggles.qml",
            "QuickPanelNotifications.qml",
            "QuickPanelEditTray.qml",
            "QuickPanelDialogs.qml",
            "QuickPanelHeadsUp.qml",
        )
        for name in expected:
            path = QP_DIR / name
            self.assertTrue(path.exists(), f"Missing extracted component: {name}")
            lines = path.read_text(encoding="utf-8").splitlines()
            self.assertLessEqual(len(lines), 700, f"{name} has {len(lines)} lines (limit 700)")


class PhoneIdleGateTest(unittest.TestCase):
    def test_settings_service_defines_idle_unload_sec_default(self):
        settings = (SHELL / "services/SettingsService.qml").read_text(encoding="utf-8")
        self.assertRegex(settings, r'"panel\.idleUnloadSec"\s*:\s*300\b')

    def test_phone_idle_gate_declares_expected_interface(self):
        gate = SHELL / "modules/mizu/phone/PhoneIdleGate.qml"
        self.assertTrue(gate.exists(), "Missing modules/mizu/phone/PhoneIdleGate.qml")
        content = gate.read_text(encoding="utf-8")
        for req in (
            "property bool activeUse",
            "property int timeoutSec",
            "property bool loaded",
            "function wake()",
            "QuickPanelMath.js",
        ):
            self.assertIn(req, content)


class QuickPanelControllerStageTest(unittest.TestCase):
    def test_quick_panel_controller_is_slim_and_preserves_api_and_ipcs(self):
        panel = QP_DIR / "QuickPanel.qml"
        content = panel.read_text(encoding="utf-8")
        lines = content.splitlines()
        self.assertLessEqual(len(lines), 600, f"QuickPanel.qml has {len(lines)} lines (limit 600)")
        for marker in ("PhoneIdleGate", "LazyLoader", "QuickPanelStage"):
            self.assertIn(marker, content)
        for ipc in ('target: "quickpanel"', 'target: "phone"', 'target: "launcherphone"',
                    'target: "applauncher"', 'target: "wallpaperpicker"', 'target: "settings"'):
            self.assertIn(ipc, content)
        for entry in (
            "function openOn(",
            "function close(",
            "function toggleOn(",
            "function openSettings(",
            "function goSettingsPage(",
            "function openWallpapers(",
            "function toggleWallpapersOn(",
            "function openAppsOn(",
            "function toggleAppsOn(",
            "function openAppsMode(",
            "function homeNow(",
            "function back(",
            "function jump(",
            "function goOn(",
            "function togglePowerOn(",
            "function alert(",
            "function claim(",
        ):
            self.assertIn(entry, content)

    def test_quick_panel_stage_exists_with_visual_tree(self):
        stage = QP_DIR / "QuickPanelStage.qml"
        self.assertTrue(stage.exists(), "Missing QuickPanelStage.qml")
        content = stage.read_text(encoding="utf-8")
        for marker in (
            "required property var controller",
            "PanelWindow",
            "PhoneBody",
            "QuickPanelFace",
            "LauncherFace",
            "SettingsStage",
            "PowerMenu",
            "SystemClock",
            "attachStage",
            "detachStage",
        ):
            self.assertIn(marker, content)

    def test_every_member_the_pieces_use_on_the_controller_and_source_exists(self):
        # QML only reports a missing member when the line runs, and the rest of that handler is then skipped.
        declared = re.compile(r"\b(?:property\s+(?:alias|[\w<>.]+)|function|signal)\s+(\w+)")
        owners = {
            r"\bcontroller\.source\.(\w+)": SHELL / "services/QuickSource.qml",
            r"\bstageRoot\.controller\.(\w+)": QP_DIR / "QuickPanel.qml",
        }
        missing = []
        for pattern, owner in owners.items():
            members = set(declared.findall(owner.read_text(encoding="utf-8")))
            for path in sorted(QP_DIR.glob("*.qml")):
                for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                    for name in re.findall(pattern, line.split("//")[0]):
                        if name not in members:
                            missing.append(f"{path.name}:{number} {name} is not in {owner.name}")
        self.assertEqual(missing, [])


if __name__ == "__main__":
    unittest.main()
