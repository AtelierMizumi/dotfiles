"""The OnePlus phone (modules/mizu/oneplus): its models, its entry points, and the rules its prototype taught.

Design: docs/superpowers/specs/2026-12-22-oneplus-phone-design.md
"""

import json
import re
import shutil
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts/phone"))
import qssg_mesh  # noqa: E402
SHELL = ROOT / "quickshell/.config/quickshell/mizu"
ONE = SHELL / "modules/mizu/oneplus"
MEMBER = re.compile(r"\b(?:property\s+(?:alias|[\w<>.]+)|function|signal)\s+(\w+)")


def part_geometry(phone_dir: Path, part: dict) -> dict:
    if "mesh" in part:
        return qssg_mesh.read_mesh(phone_dir / part["mesh"])
    return part


def read(path):
    return (SHELL / path).read_text(encoding="utf-8")


def code(path):
    """The file without its comments."""
    return re.sub(r"//.*", "", read(path))


class PhonesTest(unittest.TestCase):
    """The models to choose from (assets/phones, made by scripts/phone)."""

    def test_the_default_model_is_shipped(self):
        chosen = re.search(r'"phone\.model":\s*"([^"]+)"', read("services/SettingsService.qml")).group(1)
        self.assertIn(f'standard: "{chosen}"', read("modules/mizu/oneplus/OnePhones.qml"))
        self.assertTrue((SHELL / "assets/phones" / chosen / "phone.json").is_file())

    def test_every_shipped_model_is_whole(self):
        meshdebug = shutil.which("meshdebug") or "/usr/lib/qt6/bin/meshdebug"
        has_meshdebug = Path(meshdebug).is_file()
        for path in (SHELL / "assets/phones").glob("*/phone.json"):
            text = path.read_text(encoding="utf-8")
            self.assertRegex(text[:200], r'^\{"format":[12],"name":"[^"]+"', "OnePhones.qml reads the name from the first 200 bytes")
            data = json.loads(text)
            self.assertLessEqual(data["display"][0], data["size"][0])
            for part in data["parts"]:
                geo = part_geometry(path.parent, part)
                n = len(geo["p"]) // 3
                self.assertEqual(len(geo["n"]), len(geo["p"]))
                self.assertLess(max(geo["i"]), n)
                self.assertLess(part["look"], len(data["looks"]))
                if data["looks"][part["look"]].get("map"):
                    self.assertEqual(len(geo["t"]), 2 * n)
                if "mesh" in part:
                    mesh_path = path.parent / part["mesh"]
                    self.assertTrue(mesh_path.is_file(), part["mesh"])
                    self.assertIn("bounds", part)
                    if has_meshdebug:
                        res = subprocess.run([meshdebug, str(mesh_path)], capture_output=True, text=True)
                        self.assertEqual(res.returncode, 0, res.stderr)
                        self.assertNotIn("Failed to load", res.stdout + res.stderr, part["mesh"])
            for look in data["looks"]:
                for key in ("map", "roughMap", "metalMap"):
                    if look.get(key):
                        self.assertTrue((path.parent / look[key]).is_file(), look[key])

    def test_the_oneplus_has_its_three_keys_where_they_belong(self):
        phone_dir = SHELL / "assets/phones/oneplus-13"
        data = json.loads((phone_dir / "phone.json").read_text(encoding="utf-8"))
        side = {p["key"]: 1 if sum(part_geometry(phone_dir, p)["p"][0::3]) > 0 else -1 for p in data["parts"] if p["key"]}
        self.assertEqual(side, {"power": 1, "volume": 1, "slider": -1})

    def test_one_flat_pane_covers_the_whole_camera(self):
        phone_dir = SHELL / "assets/phones/oneplus-13"
        data = json.loads((phone_dir / "phone.json").read_text(encoding="utf-8"))
        named = {data["looks"][p["look"]]["name"]: part_geometry(phone_dir, p)["p"] for p in data["parts"]}
        pane = named["cover"]
        low = min(pane[2::3])
        self.assertAlmostEqual(max(pane[0::3]) - min(pane[0::3]), 257.8, delta=1)
        for name in ("disc", "barrel", "ring", "element", "cornea", "flash"):
            self.assertGreater(min(named[name][2::3]), low, f"{name} sticks out of the glass")

    def test_the_lenses_are_as_wide_as_on_the_real_phone(self):
        """Radii as a share of the black window's, measured on a photo of the real one. In millimetres the main and the
        telephoto come out at their own entrance pupils (23 mm f/1.6 and 73 mm f/2.6), which says which one is which."""
        phone_dir = SHELL / "assets/phones/oneplus-13"
        data = json.loads((phone_dir / "phone.json").read_text(encoding="utf-8"))
        named = {data["looks"][p["look"]]["name"]: part_geometry(phone_dir, p)["p"] for p in data["parts"]}
        xs, ys = named["cover"][0::3], named["cover"][1::3]
        cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2

        def radius(look, left, top):  # as seen from behind, where +x is on the left
            at = [x - cx for x, y in zip(named[look][0::3], named[look][1::3]) if (x > cx) == left and (y > cy) == top]
            return (max(at) - min(at)) / 2 / 40.6

        for name, look, left, top, real in (("wide", "cornea", True, True, 0.265), ("ultra", "cornea", False, True, 0.20),
                                            ("tele", "cornea", True, False, 0.365), ("flash", "flash", False, False, 0.363)):
            self.assertAlmostEqual(radius(look, left, top), real, delta=0.015, msg=name)

    def test_every_coated_look_has_its_shader(self):
        body = read("modules/mizu/oneplus/OnePlusBody.qml")
        self.assertIn('fragmentShader: "coat.frag"', body)
        self.assertTrue((ONE / "coat.frag").is_file())
        looks = json.loads((SHELL / "assets/phones/oneplus-13/phone.json").read_text(encoding="utf-8"))["looks"]
        for name in ("element", "cornea", "cover"):
            self.assertRegex(body, rf"\n        {name}: \{{ tint:")
            self.assertIn(name, [look["name"] for look in looks])

    def test_the_glass_does_not_let_the_wallpaper_through(self):
        """The picture is laid over the wallpaper by its alpha: glass blended into that too makes a hole in the phone."""
        body = read("modules/mizu/oneplus/OnePlusBody.qml")
        coated = body.split("id: coated", 1)[1].split("fragmentShader", 1)[0]
        self.assertIn("sourceAlphaBlend: solid ? CustomMaterial.NoBlend : CustomMaterial.One\n", coated)
        self.assertIn("destinationAlphaBlend: solid ? CustomMaterial.NoBlend : CustomMaterial.OneMinusSrcAlpha\n", coated)

    def test_the_settings_page_offers_them(self):
        page = read("modules/mizu/settings/SettingsLinks.qml")
        self.assertIn('SettingsService.set("phone.model"', page)
        self.assertIn("OnePhones.list", page)


class OnePhoneTest(unittest.TestCase):
    """There is one phone, and everything opens on it."""

    def test_nothing_unreachable_is_left_of_the_old_ones(self):
        for gone in ("modules/mizu/phone/PhoneBody.qml", "modules/mizu/quickPanel/QuickPanel.qml",
                     "modules/mizu/launcher/LauncherPhone.qml", "modules/mizu/display"):
            self.assertFalse((SHELL / gone).exists(), gone)

    def test_the_names_key_binds_and_scripts_use_remain(self):
        phone = read("modules/mizu/oneplus/OnePlusPhone.qml")
        for target in ("phone", "quickpanel", "launcherphone", "applauncher", "wallpaperpicker", "settings"):
            block = phone.split(f'target: "{target}"', 1)
            self.assertEqual(len(block), 2, target)
            for name in ("toggle", "show", "hide"):
                self.assertIn(f"function {name}(", block[1].split("IpcHandler", 1)[0], target)
        ipc = read("services/MizuIpc.qml")
        for name in ("launcher", "display", "quick", "settings", "clipboard", "dnd", "lock"):
            self.assertRegex(ipc, rf"function {name}\(\): void")

    def test_the_screen_selector_offers_the_modes_the_script_knows(self):
        offered = set(re.findall(r'mode:\s*"(\w+)"', read("modules/mizu/oneplus/OnePlusCast.qml")))
        script = (ROOT / "niri/.config/niri/scripts/niri-display-mode").read_text(encoding="utf-8")
        self.assertIn("pc | extend | second | mirror", script)
        self.assertEqual(offered, {"pc", "extend", "second", "mirror"})
        config = (ROOT / "niri/.config/niri/config.kdl").read_text(encoding="utf-8")
        self.assertRegex(config, r"Mod\+P [^\n]*shell-ipc display")

    def test_what_ends_the_session_asks_twice(self):
        power = read("modules/mizu/oneplus/OnePlusPower.qml")
        for action in ("powerOff", "reboot", "logout", "hibernate", "firmwareReboot"):
            row = next(line for line in power.splitlines() if f"source.{action}()" in line)
            self.assertIn("sure: true", row, action)

    def test_a_short_press_of_power_never_reaches_the_machine(self):
        keys = code("modules/mizu/oneplus/OnePlusKeys.qml")
        self.assertIn("phone.toggleScreen()", keys)
        self.assertNotRegex(keys, r"\.(sleep|lock|powerOff)\(")

    def test_the_window_is_resident_and_unloads_for_game_mode_or_lock(self):
        settings = read("services/SettingsService.qml")
        self.assertRegex(settings, r'"panel\.idleUnloadSec"\s*:\s*0\b')
        self.assertRegex(settings, r'"phone\.openMotion"\s*:\s*"spin"')
        gate = read("modules/mizu/oneplus/IdleGate.qml")
        for need in ("property bool activeUse", "property int timeoutSec", "property bool loaded", "property bool forceUnload", "function wake()"):
            self.assertIn(need, gate)

    def test_phone_prewarms_after_boot(self):
        phone = code("modules/mizu/oneplus/OnePlusPhone.qml")
        self.assertIn("prewarmTimer", phone)
        self.assertIn("forceUnload: GameModeService.enabled || LockState.desktopAsleep", phone)
        phones = code("modules/mizu/oneplus/OnePhones.qml")
        self.assertNotIn("onWantedChanged: if (!wanted) body = null", phones)

    def test_super_d_clears_search_field_every_open(self):
        phone = code("modules/mizu/oneplus/OnePlusPhone.qml")
        self.assertIn("property int drawerOpenSeq", phone)
        self.assertIn("drawerOpenSeq++", phone)
        drawer = code("modules/mizu/oneplus/OnePlusDrawer.qml")
        self.assertIn("onDrawerOpenSeqChanged", drawer)
        self.assertIn("root.clear()", drawer)

    def test_instant_open_mode_and_immediate_focus(self):
        window = code("modules/mizu/oneplus/OnePlusWindow.qml")
        self.assertIn("phone.openMotion", window)
        self.assertIn("instantOpen", window)
        self.assertIn("openSnap", window)
        self.assertIn("Qt.callLater(win.listen)", window)
        display = code("modules/mizu/oneplus/OnePlusDisplay.qml")
        self.assertIn("settledOpen", display)
        self.assertIn("blurWall", display)

    def test_media_devices_are_lazy_loaded(self):
        window = code("modules/mizu/oneplus/OnePlusWindow.qml")
        self.assertIn("id: mirrorCamLoader", window)
        self.assertIn("active: win.mirrorLive", window)

    def test_drawer_uses_script_model_without_clearing_on_hide(self):
        drawer = code("modules/mizu/oneplus/OnePlusDrawer.qml")
        self.assertIn("ScriptModel", drawer)
        self.assertNotIn("model: root.shown ? root.entries : []", drawer)


class ClockTest(unittest.TestCase):
    """Every large clock is OneClock: letters in their own proportions, and OnePlus' red 1."""

    def test_the_large_clocks_share_one_look(self):
        for name in ("OnePlusHome", "OnePlusGlow", "OnePlusControl", "OnePlusNotes"):
            text = code(f"modules/mizu/oneplus/{name}.qml")
            self.assertRegex(text, r"OneClock\s*\{[^}]*text: root\.clock", name)
            self.assertNotRegex(text, r"OneText\s*\{[^}]*text: root\.clock", name)

    def test_every_1_is_red(self):
        self.assertRegex(code("modules/mizu/oneplus/OneClock.qml"), r'=== "1" \? OneLook\.one : ')

    def test_no_text_of_the_phone_is_stretched(self):
        for path in sorted(ONE.glob("*.qml")):
            self.assertNotRegex(code(path.relative_to(SHELL)), r"\b[xy]Scale\b|font\.stretch", path.name)


class ControlCentreTest(unittest.TestCase):
    """The tiles (TileCatalog.js) and what they do (docs/superpowers/specs/2026-12-23-mizu-v3-design.md)."""

    def test_every_tile_does_something(self):
        ids = re.findall(r'\{ id: "(\w+)"', read("modules/mizu/oneplus/TileCatalog.js"))
        self.assertEqual(len(ids), 12)
        acts = code("modules/mizu/oneplus/OnePlusControl.qml").split("readonly property var acts: ({", 1)[1].split("\n    })", 1)[0]
        for name in ids:
            body = re.search(rf"\n        {name}: \{{(.*?)(?=\n        \w+: \{{|\Z)", acts, re.S)
            self.assertIsNotNone(body, name)
            for part in ("there:", "on:", "tap:"):
                self.assertIn(part, body.group(1), name)

    def test_the_order_is_text_so_a_poll_does_not_rebuild_the_tiles(self):
        control = code("modules/mizu/oneplus/OnePlusControl.qml")
        self.assertRegex(control, r"property string order: C\.order\([^\n]*\.join\(\)")

    def test_the_tiles_hold_their_place_whatever_they_show(self):
        tile = code("modules/mizu/oneplus/OnePlusControl.qml").split("id: tile\n", 1)[1]
        self.assertRegex(tile, r"width: 94\b")
        self.assertRegex(tile, r"x: 22 \+ 94 \* \(index % 4\)")


class BesideTheBarTest(unittest.TestCase):
    def test_a_click_on_the_bar_reaches_the_bar_while_the_phone_is_open(self):
        window = code("modules/mizu/oneplus/OnePlusWindow.qml")
        mask = window.split("mask: Region {", 1)[1].split("Item {", 1)[0]
        self.assertIn("win.phone.open ? stage : none", mask, "everywhere else a click puts the phone away")
        self.assertRegex(mask, r"Region \{ item: barStrip; intersection: Intersection\.Subtract \}")
        strip = window.split("id: barStrip", 1)[1].split("\n    }", 1)[0]
        self.assertIn('SettingsService.flag("bar.visible") && !BarPositionService.vertical', strip)
        self.assertRegex(strip, r"60 \* ShellScale\.forScreen\(win\.screen\)")
        self.assertIn('BarPositionService.position === "bottom" ? win.height - height : 0', strip)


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

    def test_the_phone_is_built_before_it_rises(self):
        # Out of view it is not drawn at all, so the first visible frame did the work and stood still for a second.
        window = code("modules/mizu/oneplus/OnePlusWindow.qml")
        self.assertRegex(window, r"opacity: win\.ready \? 1 : 0\.0\d+")
        self.assertRegex(window, r"y: win\.ready \? win\.restY - body\.y3 : 0")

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


class SideVolumeHudTest(unittest.TestCase):
    """The volume bar on the phone's display follows the side keys, so it must read the live sink (OSDSource),
    not QuickSource's wpctl poll, which only refreshes after a poll and so sticks at the value it spawned with."""

    def test_the_bar_reads_the_live_sink(self):
        hud = code("modules/mizu/oneplus/OnePlusHud.qml")
        self.assertIn("OSDSource.speakerVolume", hud)
        self.assertIn("OSDSource.speakerMuted", hud)
        self.assertNotIn("root.source.speakerVolume", hud)
        self.assertNotIn("root.source.speakerOn", hud)

