"""Every file of the mizu shell is referred to by something (scripts/dev/orphans.py): an upstream file nothing uses any
more is dead weight in the stow package and noise for the next reader."""

import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MIZU = ROOT / "quickshell/.config/quickshell/mizu"


def waits_for_its_surface(name, gallery):
    """The shared glass is built before the surfaces that use it (plans 2026-12-23-mizu-v3-*). Until those land, a part
    shown in the gallery counts as used. Plan 0, Task 7 removes this exception."""
    path = Path(name)
    return "modules/common/glass" in path.as_posix() and path.stem in gallery


class OrphanFilesTest(unittest.TestCase):
    def test_no_file_of_the_shell_is_unreferenced(self):
        result = subprocess.run([sys.executable, "-I", "-B", str(ROOT / "scripts/dev/orphans.py"), str(MIZU)],
                                capture_output=True, text=True, check=True)
        gallery = (ROOT / "scripts/dev/gallery/shell.qml").read_text(encoding="utf-8")
        orphans = [name for name in result.stdout.split() if not waits_for_its_surface(name, gallery)]
        self.assertEqual(orphans, [], "unreferenced files (delete them, or use them)")


if __name__ == "__main__":
    unittest.main()
