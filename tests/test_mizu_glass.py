"""The shared glass (modules/common/glass): one pass draws fill, corner and border, and the baked shader is current."""

import hashlib
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GLASS = ROOT / "quickshell/.config/quickshell/mizu/modules/common/glass"


def read(name):
    return (GLASS / name).read_text(encoding="utf-8")


class GlassPaneTest(unittest.TestCase):
    def test_pane_has_no_second_border(self):
        src = read("GlassPane.qml")
        self.assertNotRegex(src, r"(?m)^(?!\s*//).*\bborder\s*(\.|\{)")
        self.assertIn("ShaderEffect", src)

    def test_shader_is_baked_from_this_source(self):
        noted = dict(reversed(line.split()) for line in (ROOT / "scripts/dev/shaders.sha256").read_text().splitlines())
        source = GLASS / "glass.frag"
        self.assertEqual(noted[str(source.relative_to(ROOT))], hashlib.sha256(source.read_bytes()).hexdigest(),
                         "run scripts/dev/build-shaders.sh")
        self.assertGreater((GLASS / "glass.frag.qsb").stat().st_size, 0)

    def test_uniforms_do_not_use_names_qt_keeps_for_itself(self):
        # ShaderEffect maps properties to uniforms by name, and Item's own top, bottom, ... are FINAL.
        self.assertNotRegex(read("glass.frag"), r"\b(vec4|float|vec2)\s+(top|bottom|left|right|scale|x|y|z|width|height)\s*;")

    def test_every_uniform_has_its_property(self):
        block = re.search(r"uniform\s+\w+\s*\{(.*?)\}", read("glass.frag"), re.S).group(1)
        names = set(re.findall(r"\b(?:float|vec2|vec4)\s+(\w+)\s*;", block)) - {"qt_Opacity"}
        pane = read("GlassPane.qml")
        for name in names:
            self.assertRegex(pane, rf"property \w+ {name}\b", f"GlassPane sets no {name}")


class NiriRuleTest(unittest.TestCase):
    def test_no_rule_puts_an_effect_on_the_shells_surfaces(self):
        # It would hide the bar and the windows behind every surface that is larger than its glass (seen 2026-12-23).
        for name in ("niri/.config/niri/config.kdl", "scripts/dev/nested-niri.kdl"):
            text = "\n".join(line.split("//")[0] for line in (ROOT / name).read_text(encoding="utf-8").splitlines())
            for rule in re.findall(r"^layer-rule\s*\{(.*?)^\}", text, re.S | re.M):
                self.assertFalse("background-effect" in rule and "mizu" in rule, name + ": " + rule)


class GlassTokensTest(unittest.TestCase):
    def test_the_numbers_the_design_fixes(self):
        src = read("Glass.qml")
        for name, value in (("openMs", "520"), ("closeMs", "240"), ("fadeMs", "220"), ("overshoot", "0.87"),
                            ("radiusCard", "38"), ("radiusPanel", "40"), ("power", "2.6")):
            self.assertRegex(src, rf"readonly property \w+ {name}: {re.escape(value)}\b")

    def test_no_color_is_named_like_a_signal_handler(self):
        self.assertEqual(re.findall(r"property\s+color\s+(on[A-Z]\w*)", read("Glass.qml")), [])


if __name__ == "__main__":
    unittest.main()
