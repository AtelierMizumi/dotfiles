#!/usr/bin/env python3
"""Sync the Mizu palette (~/.cache/mizu/tokens.json) into the Spicetify "mizu" theme.

Writes color.ini and, when it changed, asks Spicetify to re-inject colors. Run it by hand, from the
spotify-theme-sync.path unit (fires when tokens.json is rewritten after a wallpaper/palette change),
or from scripts/spotify-setup.sh.
"""
import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path

# Spicetify color key -> Mizu token (see ~/.cache/mizu/tokens.json "color").
MAP = {
    "text": "ink",
    "subtext": "inkMuted",
    "main": "paper",
    "main-elevated": "surfaceHover",
    "highlight": "surface",
    "highlight-elevated": "surfaceRing",
    "sidebar": "shadow",
    "player": "shadow",
    "card": "surface",
    "shadow": "outline",
    "selected-row": "ink",
    "button": "accent",
    "button-active": "accent2",
    "button-disabled": "surfaceDivider",
    "tab-active": "surfaceRing",
    "notification": "surface",
    "notification-error": "danger",
    "misc": "ring",
}

DEFAULT_TOKENS = Path.home() / ".cache/mizu/tokens.json"
DEFAULT_OUT = Path.home() / ".config/spicetify/Themes/mizu/color.ini"


def build_color_ini(tokens):
    color = tokens["color"]
    lines = ["[mizu]"]
    for key, token in MAP.items():
        lines.append(f"{key} = {color[token].lstrip('#').lower()}")
    return "\n".join(lines) + "\n"


def apply_spicetify():
    spice = shutil.which("spicetify")
    if not spice:
        print("spicetify not installed; color.ini written only", file=sys.stderr)
        return 0
    code = subprocess.run([spice, "apply", "-n"], capture_output=True, text=True).returncode
    # refresh re-injects CSS into a running Spotify; it fails harmlessly when Spotify is closed.
    subprocess.run([spice, "refresh"], capture_output=True, text=True)
    return code


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--tokens", type=Path, default=DEFAULT_TOKENS)
    ap.add_argument("--out", type=Path, default=DEFAULT_OUT)
    ap.add_argument("--no-apply", action="store_true", help="only write color.ini")
    args = ap.parse_args(argv)

    ini = build_color_ini(json.loads(args.tokens.read_text()))
    if args.out.exists() and args.out.read_text() == ini:
        print("unchanged")
        return 0
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(ini)
    print("changed")
    return 0 if args.no_apply else apply_spicetify()


if __name__ == "__main__":
    sys.exit(main())
