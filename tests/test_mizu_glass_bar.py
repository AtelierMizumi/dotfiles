"""The glass bar (modules/mizu/bar/glass): what must stay true whatever it looks like. How it behaves when it runs is
checked by scripts/dev/bar-shake.sh."""

import re
import unittest
from pathlib import Path

SHELL = Path(__file__).resolve().parent.parent / "quickshell/.config/quickshell/mizu"
BAR = SHELL / "modules/mizu/bar/glass"


def read(rel):
    return (SHELL / rel).read_text(encoding="utf-8")


class GlassBarTest(unittest.TestCase):
    def test_it_is_a_style_of_its_own_and_replaces_the_old_window(self):
        self.assertIn('"glass"', read("services/BarStyleService.qml"))
        shell = read("shell.qml")
        self.assertIn("!shellRoot.glassBar", shell)
        self.assertRegex(shell, r"glassBar: BarStyleService\.glass && !BarPositionService\.vertical")

    def test_an_island_takes_its_width_from_the_table(self):
        bar = (BAR / "GlassBar.qml").read_text()
        for side in ("left", "right"):
            self.assertRegex(bar, rf"width: (win\.gameMode \? 0 : )?win\.places\.{side}\.width")
        for path in BAR.glob("*.qml"):
            self.assertNotIn("implicitWidth:", path.read_text(), f"{path.name}: a width that follows its content")

    def test_the_centre_island_moves_only_for_something_new(self):
        # The one exception to "still boxes", asked for by the owner: it fits the song or the notification. It is measured
        # when one of these arrives, not when a number in it changes.
        bar = (BAR / "GlassBar.qml").read_text()
        self.assertEqual(len(re.findall(r"I\.center\(", bar)), 1)
        self.assertRegex(bar, r"NumberAnimation \{ id: fit;[^}]*property: \"span\"")
        self.assertNotRegex(bar, r"Behavior on (width|span)")

    def test_nothing_in_it_listens_to_the_music(self):
        # The old bar redrew 60 times a second for its dots: half of a core.
        # MediaAura is not in the bar but in the panel under it: the owner asked for colours that move with the song there.
        for path in BAR.glob("*.qml"):
            if path.name != "MediaAura.qml":
                self.assertNotRegex(path.read_text(), r"SpectrumService|BarDots|FrameAnimation", path.name)

    def test_the_aura_listens_only_while_it_is_seen_and_playing(self):
        aura = (BAR / "MediaAura.qml").read_text()
        self.assertIn("readonly property bool active: root.visible && root.playing && !Glass.reduced", aura)
        self.assertEqual(len(re.findall(r"\bProcess\s*\{\s*running: root\.active\n", aura)), 1)
        self.assertEqual(len(re.findall(r"\b(?:Process|FrameAnimation)\s*\{", aura)), 2)
        self.assertRegex(aura, r"FrameAnimation\s*\{\s*running: root\.active \|\| root\.energy > 0\.01\n")
        users = [path.name for path in BAR.glob("*.qml") if "MediaAura {" in path.read_text()]
        self.assertEqual(users, ["DayPanel.qml"])

    def test_made_up_data_only_in_the_test_shell(self):
        probe = read("services/BarProbe.qml")
        self.assertIn("MIZU_DEV_STATE", probe)
        for name in ("feed", "notice", "grow"):
            body = re.search(rf"function {name}\(.*?\n        \}}", probe, re.S).group(0)
            self.assertIn("if (!root.dev)", body, name)

    def test_closing_a_program_asks_first_and_never_kills(self):
        panel = (BAR / "LoadPanel.qml").read_text()
        self.assertEqual(len(re.findall(r"busiest\.close\(", panel)), 1)
        self.assertRegex(panel, r"visible: row\.asking[\s\S]{0,260}busiest\.close\(")
        script = read("scripts/system/top-processes.sh")
        self.assertIn("kill -TERM", script)
        self.assertNotRegex(script, r"kill\s+-(9|KILL)|pkill|killall")


if __name__ == "__main__":
    unittest.main()
