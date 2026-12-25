"""The services behind the Control Centre's tiles, really running, against stand-in programs. No screen is needed."""

import json
import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SHELL = ROOT / "quickshell/.config/quickshell/mizu"
SERVICES = ("VpnService", "EqService", "InputMethodService", "DisplayModeService", "WaydroidService", "QuietTimer")


def run(box, change=()):
    """Start the test shell in `box` and return what it said, and the changing calls the programs got."""
    subprocess.run(["bash", str(ROOT / "scripts/dev/fake-tools.sh"), str(box)], check=True)
    for name, value in change:
        (box / "state" / name).write_text(value + "\n")
    root = box / "root"
    root.mkdir()
    for part in ("modules", "services", "scripts", "assets", "data"):
        (root / part).symlink_to(SHELL / part)
    shutil.copy(ROOT / "tests/qs/toggle-services.qml", root / "shell.qml")
    (box / "run").mkdir(mode=0o700)
    env = {"PATH": f"{box}/bin:/usr/bin:/bin", "HOME": str(box / "home"), "XDG_RUNTIME_DIR": str(box / "run"), "LANG": "C.UTF-8",
           "QT_QPA_PLATFORM": "offscreen", "FAKE_STATE": str(box / "state"), "QT_QUICK_BACKEND": "software"}
    out = subprocess.run(["quickshell", "-p", str(root / "shell.qml")], env=env, capture_output=True, text=True, timeout=40)
    text = re.sub(r"\x1b\[[0-9;]*m", "", out.stdout + out.stderr)
    said = {}
    for line in re.findall(r"SAY (.*)", text):
        name, value = line.split("|", 1)
        said[name] = json.loads(value)
    if "end" not in said:
        raise AssertionError(text[-3000:])
    return said, (box / "state/log").read_text().splitlines(), text


@unittest.skipUnless(shutil.which("quickshell") and os.path.exists("/usr/bin/quickshell"), "needs quickshell")
class ToggleServicesTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with tempfile.TemporaryDirectory() as tmp:
            cls.said, cls.log, cls.text = run(Path(tmp), [("warp", "on"), ("waydroid", "on"), ("delay", "0.2")])

    def test_they_read_what_is_on(self):
        self.assertEqual(self.said["available"], [True] * 5)
        self.assertEqual(self.said["vpn"], "warp")
        self.assertEqual(self.said["last"], "warp", "what is on is what a tap brings back")
        self.assertEqual(self.said["eq"], "ath_m40x_neutral_eq")
        self.assertEqual(self.said["typing"], ["lotus", ["keyboard-us", "lotus", "anthy"]])

    def test_two_quick_taps_the_last_wins(self):
        self.assertEqual(self.said["vpn after two taps"], ["tailscale", False, False, "", "tailscale"])
        calls = [c for c in self.log if c.split()[0] in ("dns", "warp-cli", "tailscale")]
        self.assertEqual(calls[:2], ["warp-cli disconnect", "tailscale up --timeout=15s"], "nextdns was never switched on")

    def test_next_steps_on(self):
        self.assertEqual(self.said["eq after next"], "ath_m40x_harman_modern")
        self.assertEqual(self.said["typing after next"], "anthy")
        self.assertEqual(self.log.count("fcitx5-remote -s anthy"), 2, "once more for the window that gets the keyboard back")

    def test_waydroid_stops(self):
        self.assertFalse(self.said["waydroid after stop"])
        self.assertIn("waydroid session stop", self.log)

    def test_the_quiet_hour_ends_when_notifications_are_switched_on_by_hand(self):
        self.assertEqual(self.said["quiet"], [False, 60])
        self.assertEqual(self.said["quiet ended by hand"], 0)

    def test_a_tap_switches_off_and_a_failure_is_told(self):
        self.assertEqual(self.said["vpn after toggle"], "")
        self.assertEqual(self.said["vpn when it fails"], ["", False, "tailscale: not this time"])

    def test_nothing_is_wrong_in_the_files(self):
        self.assertNotRegex(self.text, r"(?m)^.*(WARN|ERROR).*(services/|TypeError|ReferenceError).*$")


@unittest.skipUnless(os.path.exists("/usr/bin/quickshell"), "needs quickshell")
class MissingToolsTest(unittest.TestCase):
    def test_a_missing_program_hides_its_tile_and_stops_nothing(self):
        with tempfile.TemporaryDirectory() as tmp:
            said, _, _ = run(Path(tmp), [("missing", " dns warp-cli tailscale pactl fcitx5-remote waydroid "), ("delay", "0")])
        self.assertEqual(said["available"], [False, False, False, True, False])


class InterfaceTest(unittest.TestCase):
    def test_every_service_says_whether_it_is_there_busy_or_failed(self):
        for name in SERVICES:
            src = (SHELL / f"services/{name}.qml").read_text(encoding="utf-8")
            for member in ("available", "busy", "error"):
                self.assertRegex(src, rf"property (\w+) {member}\b", f"{name}.{member}")
            self.assertIn("function refresh()", src, name)

    def test_every_question_has_a_time_limit(self):
        for name in SERVICES:
            src = (SHELL / f"services/{name}.qml").read_text(encoding="utf-8")
            for ask in re.findall(r'\bask: "(.*)"$', src, re.M):
                for tool in ("dns status", "warp-cli status", "tailscale status", "waydroid status", "fcitx5-remote -n", "pactl ", "niri msg"):
                    for m in re.finditer(re.escape(tool), ask):
                        self.assertTrue(ask[:m.start()].endswith("timeout 3 "), f"{name}: {tool}")

    def test_the_terms_of_warp_are_never_accepted_for_the_owner(self):
        for path in (SHELL / "services").glob("*.qml"):
            self.assertNotIn("--accept-tos", path.read_text(encoding="utf-8"), path.name)


if __name__ == "__main__":
    unittest.main()
