"""Tests for scripts/spotify-theme-sync.py: Mizu tokens.json -> Spicetify color.ini."""
import importlib.util
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "scripts" / "spotify-theme-sync.py"

TOKENS = {
    "schema": "mizu.tokens/1",
    "mode": "dark",
    "color": {
        "accent": "#67c1e4", "accent2": "#89baee", "shadow": "#0d1014",
        "surface": "#122b40", "surfaceHover": "#163650", "surfaceDivider": "#5d6b71",
        "surfaceRing": "#1b4160", "ring": "#326788", "ink": "#f2f3f3",
        "inkMuted": "#d6dbdd", "onAccent": "#182125", "paper": "#102638",
        "danger": "#ff9b9f", "warning": "#efa34b", "outline": "#1a2027",
    },
}


def load():
    spec = importlib.util.spec_from_file_location("sts", SCRIPT)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


class SyncTests(unittest.TestCase):
    def test_color_ini_maps_tokens_without_hash(self):
        ini = load().build_color_ini(TOKENS)
        self.assertIn("[mizu]", ini)
        self.assertIn("text = f2f3f3", ini)
        self.assertIn("subtext = d6dbdd", ini)
        self.assertIn("main = 102638", ini)
        self.assertIn("button = 67c1e4", ini)
        self.assertIn("notification-error = ff9b9f", ini)
        self.assertNotIn("#", ini)

    def test_all_spicetify_keys_present(self):
        ini = load().build_color_ini(TOKENS)
        for key in ("text", "subtext", "main", "main-elevated", "highlight",
                    "highlight-elevated", "sidebar", "player", "card", "shadow",
                    "selected-row", "button", "button-active", "button-disabled",
                    "tab-active", "notification", "notification-error", "misc"):
            self.assertRegex(ini, rf"(?m)^{key} = [0-9a-f]{{6}}$")

    def test_missing_color_is_an_error(self):
        bad = {"color": {"ink": "#ffffff"}}
        with self.assertRaises(KeyError):
            load().build_color_ini(bad)

    def test_cli_writes_only_when_changed(self):
        with tempfile.TemporaryDirectory() as d:
            tok = Path(d) / "tokens.json"
            tok.write_text(json.dumps(TOKENS))
            out = Path(d) / "color.ini"
            cmd = [sys.executable, "-I", "-B", str(SCRIPT), "--tokens", str(tok),
                   "--out", str(out), "--no-apply"]
            r = subprocess.run(cmd, capture_output=True, text=True)
            self.assertEqual(r.returncode, 0, r.stderr)
            self.assertIn("changed", r.stdout)
            r = subprocess.run(cmd, capture_output=True, text=True)
            self.assertEqual(r.returncode, 0, r.stderr)
            self.assertIn("unchanged", r.stdout)


if __name__ == "__main__":
    unittest.main()
