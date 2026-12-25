"""Static check that every app or URL the Mizu shell opens goes through niri (`niri msg action spawn --`), so each app gets
its own app-niri-*.scope in app.slice instead of sharing the shell's scope. The pure argv logic is tested in
tests/js/launch-test/launch_argv_unit.js; this file checks the QML call sites use it.
"""

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MIZU = ROOT / "quickshell/.config/quickshell/mizu"


def read(rel):
    return (MIZU / rel).read_text(encoding="utf-8")


class LaunchHelperTests(unittest.TestCase):
    def test_helper_exists_and_wraps_with_niri_spawn(self):
        src = read("services/AppLaunch.js")
        self.assertIn("function niriSpawnArgv(", src)
        self.assertIn("function appSpawnArgv(", src)
        self.assertIn('"msg", "action", "spawn", "--"', src)

    def test_helper_falls_back_for_run_in_terminal(self):
        src = read("services/AppLaunch.js")
        self.assertIn("runInTerminal", src)


class CallSiteTests(unittest.TestCase):
    def test_app_source_launch_uses_niri_then_execute_fallback(self):
        src = read("services/AppSource.qml")
        self.assertIn('import "AppLaunch.js" as Launch', src)
        self.assertIn("Launch.appSpawnArgv(app, Quickshell.env(\"NIRI_SOCKET\"))", src)
        launch = src[src.index("function launch(app)"):]
        self.assertIn("app.execute()", launch)
        self.assertLess(launch.index("Launch.appSpawnArgv"), launch.index("app.execute()"))

    def test_extras_open_url_uses_niri(self):
        src = read("services/ExtrasSource.qml")
        self.assertIn('import "AppLaunch.js" as Launch', src)
        open_url = src[src.index("function openUrl(url)"):src.index("function typeText")]
        self.assertIn('const argv = ["xdg-open", url]', open_url)
        self.assertIn('Launch.niriSpawnArgv(argv, Quickshell.env("NIRI_SOCKET")) ?? argv', open_url)

    def test_quick_source_settings_launchers_use_niri(self):
        src = read("services/QuickSource.qml")
        self.assertIn('import "AppLaunch.js" as Launch', src)
        helper = src[src.index("function openSettingsApp(kind)"):src.index("function openNetworkSettings()")]
        self.assertIn("Launch.niriSpawnArgv(argv, Quickshell.env(\"NIRI_SOCKET\")) ?? argv", helper)
        self.assertIn('openSettingsApp("wifi")', src)
        self.assertIn('openSettingsApp("bluetooth")', src)

    def test_settings_open_the_niri_config_through_niri(self):
        src = read("modules/mizu/settings/SettingsLinks.qml")
        self.assertIn('import "../../../services/AppLaunch.js" as Launch', src)
        self.assertIn('const argv = ["xdg-open", Quickshell.env("HOME") + "/.config/niri/config.kdl"]', src)
        self.assertIn('Launch.niriSpawnArgv(argv, Quickshell.env("NIRI_SOCKET")) ?? argv', src)


if __name__ == "__main__":
    unittest.main()
