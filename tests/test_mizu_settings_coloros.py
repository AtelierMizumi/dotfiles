"""Tests for ColorOS 17 Settings revamp, context actions, and multi-monitor brightness."""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SHELL = ROOT / "quickshell/.config/quickshell/mizu"
SETTINGS = SHELL / "modules/mizu/settings"


def read(rel):
    return (SHELL / rel).read_text(encoding="utf-8")


class SettingsServiceEnhancementsTest(unittest.TestCase):
    def test_supports_single_key_reset_and_modified_check(self):
        src = read("services/SettingsService.qml")
        self.assertIn("function resetKey(key)", src)
        self.assertIn("function isModified(key)", src)

    def test_defines_control_pinned_and_brightness_sync_defaults(self):
        src = read("services/SettingsService.qml")
        self.assertRegex(src, r'"control\.pinned"\s*:\s*\[\]')
        self.assertRegex(src, r'"display\.syncBrightness"\s*:\s*false')


class ColorOSSettingsPrimitivesTest(unittest.TestCase):
    def test_design_tokens_and_context_menu_exist(self):
        self.assertTrue((SETTINGS / "SettingsLook.qml").is_file())
        self.assertTrue((SETTINGS / "SettingContextMenu.qml").is_file())
        self.assertTrue((SETTINGS / "SettingsPageDisplay.qml").is_file())

    def test_controls_do_not_use_sekaipop_leaning_frames(self):
        for name in (
            "SectionCard.qml",
            "SettingToggle.qml",
            "SettingSlider.qml",
            "SettingStepper.qml",
            "SettingChoice.qml",
            "SettingAction.qml",
            "SettingText.qml",
            "SettingChip.qml",
        ):
            src = (SETTINGS / name).read_text(encoding="utf-8")
            self.assertNotIn("LeanKey", src, f"{name} should not use LeanKey")
            self.assertNotIn("LeanTile", src, f"{name} should not use LeanTile")
            self.assertNotIn("Slant {", src, f"{name} should not use Slant")

    def test_controls_support_long_press_and_right_click_context_properties(self):
        for name in (
            "SettingToggle.qml",
            "SettingSlider.qml",
            "SettingStepper.qml",
            "SettingChoice.qml",
            "SettingAction.qml",
            "SettingText.qml",
        ):
            src = (SETTINGS / name).read_text(encoding="utf-8")
            self.assertIn("property string settingKey", src, name)
            self.assertIn("property string copyValue", src, name)
            self.assertIn("property string pinId", src, name)
            self.assertIn("onPressAndHold", src, name)
            self.assertIn("Qt.RightButton", src, name)

    def test_display_page_exposes_per_monitor_brightness_and_theme_preview(self):
        src = (SETTINGS / "SettingsPageDisplay.qml").read_text(encoding="utf-8")
        self.assertIn("BrightnessService.monitors", src)
        self.assertIn("BrightnessService.setMonitor", src)
        self.assertIn("BrightnessService.setGlobal", src)
        self.assertIn("BrightnessService.redetect", src)
        self.assertIn("display.syncBrightness", src)
        self.assertIn('SettingsService.set("theme.mode"', src)

    def test_settings_face_is_master_detail_with_display_page_and_context_overlay(self):
        src = (SETTINGS / "SettingsFace.qml").read_text(encoding="utf-8")
        self.assertIn('id: "display"', src)
        self.assertIn("SettingContextMenu", src)
        self.assertIn("SettingsPageDisplay", src)
        self.assertNotIn("PhoneBackdrop", src)
        self.assertNotIn("HubTile", src)
        self.assertNotIn("LeanNavKey", src)

    def test_no_settings_file_uses_thick_sekaipop_borders_or_hard_shadows(self):
        for path in sorted(SETTINGS.glob("*.qml")):
            src = path.read_text(encoding="utf-8")
            self.assertNotRegex(src, r"border\.width:\s*[3-9]", f"{path.name} still has thick SekaiPop border")
            self.assertNotIn("pLineShadow", src, f"{path.name} still uses pLineShadow")

    def test_control_centre_turns_pinned_toggles_into_tiles_once(self):
        # v3 (docs/superpowers/specs/2026-12-23-mizu-v3-design.md): no row of pins any more, and no dot matrix.
        src = read("modules/mizu/oneplus/OnePlusControl.qml")
        adopt = src.split("function adoptPins()", 1)[1].split("\n    }\n", 1)[0]
        self.assertIn("SettingsService.loaded", adopt, "a change before the file is read would overwrite it")
        self.assertIn('C.adopt(', adopt)
        self.assertIn('SettingsService.set("control.pinned", [])', adopt)
        for path in (SHELL / "modules/mizu/oneplus").glob("*.qml"):
            self.assertNotIn("BarDots", path.read_text(encoding="utf-8"), path.name)

    def test_pinning_from_settings_shows_or_hides_a_tile(self):
        look = read("modules/mizu/settings/SettingsLook.qml")
        self.assertNotIn("control.pinned", look)
        self.assertIn('SettingsService.set("control.tiles"', look)
        self.assertIn("SettingsLook.canPin(root.pinId)", read("modules/mizu/settings/SettingContextMenu.qml"), "`bar` has no tile")


if __name__ == "__main__":
    unittest.main()
