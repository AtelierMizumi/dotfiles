"""The two seams of the palette tool: reading a wallpaper into a Grid, and generating roles from a wallpaper.

Plus the file side: the niri colors file and atomic writes.
"""

from __future__ import annotations

import json
import os
import re
import subprocess
from pathlib import Path

from . import analysis

GRID_WIDTH = 96
GRID_HEIGHT = 54
_TIMEOUT_SECONDS = 60


class ImageError(Exception):
    """The wallpaper could not be decoded."""


class GeneratorError(Exception):
    """The color generator failed or answered with something unusable."""


def _read_grid_pil(path: str | os.PathLike) -> analysis.Grid:
    """Same fill-and-crop as the magick path, with Pillow (used when ImageMagick is not installed)."""
    try:
        from PIL import Image, ImageOps
    except ImportError as exc:
        raise ImageError("neither magick nor Pillow is available (pacman -S imagemagick python-pillow)") from exc
    try:
        with Image.open(path) as img:
            img.seek(0)
            if "A" in img.getbands() or "transparency" in img.info:
                img = img.convert("RGBA")
                flat = Image.new("RGB", img.size, "white")
                flat.paste(img, mask=img.getchannel("A"))
                img = flat
            else:
                img = img.convert("RGB")
            img = ImageOps.fit(img, (GRID_WIDTH, GRID_HEIGHT), Image.LANCZOS, centering=(0.5, 0.5))
            data = img.tobytes()
    except (OSError, ValueError, Image.DecompressionBombError) as exc:
        raise ImageError(f"Pillow could not read {path}: {exc}") from exc
    pixels = [(data[i] / 255, data[i + 1] / 255, data[i + 2] / 255) for i in range(0, len(data), 3)]
    return analysis.Grid(GRID_WIDTH, GRID_HEIGHT, pixels)


def read_grid(path: str | os.PathLike) -> analysis.Grid:
    """Decode the wallpaper with ImageMagick (Pillow when `magick` is missing), fill-and-crop it to 96x54 the way a fill-mode wallpaper is shown."""
    command = [
        "magick", f"{path}[0]", "-background", "white", "-alpha", "remove", "-alpha", "off",
        "-resize", f"{GRID_WIDTH}x{GRID_HEIGHT}^", "-gravity", "center", "-extent", f"{GRID_WIDTH}x{GRID_HEIGHT}",
        "-depth", "8", "rgb:-",
    ]
    try:
        result = subprocess.run(command, capture_output=True, check=False, timeout=_TIMEOUT_SECONDS)
    except FileNotFoundError:
        return _read_grid_pil(path)
    except (OSError, subprocess.TimeoutExpired) as exc:
        raise ImageError(f"magick could not run: {exc}") from exc
    data = result.stdout
    if result.returncode != 0 or len(data) != GRID_WIDTH * GRID_HEIGHT * 3:
        detail = result.stderr.decode(errors="replace").strip().splitlines()
        raise ImageError(f"magick could not read {path}: {detail[0] if detail else f'exit {result.returncode}'}")
    pixels = [(data[i] / 255, data[i + 1] / 255, data[i + 2] / 255) for i in range(0, len(data), 3)]
    return analysis.Grid(GRID_WIDTH, GRID_HEIGHT, pixels)


def noctalia_generator(path: str | os.PathLike):
    """generate(scheme, mode) -> role dict, from `noctalia theme` on this wallpaper."""

    def generate(scheme: str, mode: str) -> dict:
        flag = "--dark" if mode == "dark" else "--light"
        command = ["noctalia", "theme", str(path), "--scheme", scheme, flag]
        try:
            result = subprocess.run(command, capture_output=True, text=True, check=False, timeout=_TIMEOUT_SECONDS)
        except (OSError, subprocess.TimeoutExpired) as exc:
            raise GeneratorError(f"noctalia theme could not run: {exc}") from exc
        if result.returncode != 0:
            raise GeneratorError(f"noctalia theme exited {result.returncode}: {result.stderr.strip()[:200]}")
        try:
            roles = json.loads(result.stdout)
        except ValueError as exc:
            raise GeneratorError(f"noctalia theme printed no JSON: {exc}") from exc
        if not isinstance(roles, dict):
            raise GeneratorError("noctalia theme printed JSON that is not an object")
        return roles

    return generate


_HEX = re.compile(r"[0-9a-f]{6}")
_NIRI_COLOR_KEYS = ("accent", "surfaceDivider", "danger")


def _plain_hex(value) -> bool:
    return isinstance(value, str) and len(value) == 7 and value[0] == "#" and bool(_HEX.fullmatch(value[1:]))


def niri_colors_ok(tokens) -> bool:
    """True when the three colors the niri file uses are plain #rrggbb strings (a cache entry could be edited)."""
    try:
        return all(_plain_hex(tokens["color"][key]) for key in _NIRI_COLOR_KEYS)
    except (KeyError, TypeError):
        return False


def render_niri_kdl(tokens: dict) -> str:
    """The focus ring and insert hint, for `include optional=true "colors.kdl"` in niri's config.

    The file holds nothing but fixed text and three validated hex colors. The wallpaper path is left out on purpose:
    file names are outside input, and KDL ends a // comment at CR, LF, NEL, VT, FF, LS and PS.
    """
    if not niri_colors_ok(tokens):
        raise ValueError("the tokens hold a color that is not plain #rrggbb")
    colors = tokens["color"]
    return (
        "// Rendered by mizu_palette.py. The next wallpaper change rewrites this file.\n"
        "layout {\n"
        "    focus-ring {\n"
        f'        active-color "{colors["accent"]}"\n'
        f'        inactive-color "{colors["surfaceDivider"]}"\n'
        f'        urgent-color "{colors["danger"]}"\n'
        "    }\n"
        "    insert-hint {\n"
        f'        color "{colors["accent"]}80"\n'
        "    }\n"
        "}\n"
    )


def _temp_for(path: Path) -> Path:
    return path.with_name(f"{path.name}.tmp{os.getpid()}")


def _write_temp(path: Path, text: str) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = _temp_for(path)
    with open(temp, "w", encoding="utf-8") as handle:
        handle.write(text)
        handle.flush()
        os.fsync(handle.fileno())
    return temp


def atomic_write(path: str | os.PathLike, text: str) -> None:
    """Write via a temp file in the same directory and a rename, so a reader never sees half a file."""
    target = Path(path)
    temp = _write_temp(target, text)
    try:
        os.replace(temp, target)
    except BaseException:
        temp.unlink(missing_ok=True)
        raise


def write_pair(first: str | os.PathLike, first_text: str, second: str | os.PathLike, second_text: str) -> None:
    """Both files are prepared before either is replaced; an error removes whatever temp file is left."""
    targets = [Path(first), Path(second)]
    temps: list[Path] = []
    try:
        temps.append(_write_temp(targets[0], first_text))
        temps.append(_write_temp(targets[1], second_text))
        for temp, target in zip(list(temps), targets):
            os.replace(temp, target)
            temps.remove(temp)
    finally:
        for temp in temps:
            temp.unlink(missing_ok=True)
