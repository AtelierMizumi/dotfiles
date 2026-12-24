#!/usr/bin/env python3
"""Regression test suite for wallpaper toggling, static wallpaper browsing,
Live2D card rendering and pagination in the Mizu shell settings."""

from pathlib import Path
import math
import unittest

ROOT = Path(__file__).resolve().parent.parent
MIZU_DIR = ROOT / "quickshell/.config/quickshell/mizu"


class WallpaperLayerRegressionTest(unittest.TestCase):
    """Verifies WallpaperLayer.qml does not introduce binding loops and properly reloads."""

    def setUp(self):
        self.layer_file = MIZU_DIR / "modules/mizu/background/WallpaperLayer.qml"
        self.assertTrue(self.layer_file.is_file(), f"missing {self.layer_file}")
        self.content = self.layer_file.read_text(encoding="utf-8")

    def test_no_win_screen_in_visible_binding(self):
        """Binding on visible must not read win.screen directly (causes Wayland unmap cyclic binding loop)."""
        lines = [line.strip() for line in self.content.splitlines() if line.strip().startswith("visible:")]
        self.assertTrue(len(lines) > 0, "No visible binding found in WallpaperLayer.qml")
        for line in lines:
            self.assertNotIn(
                "win.screen ?",
                line,
                "WallpaperLayer.qml uses win.screen in visible binding, which triggers binding loops on unmap",
            )

    def test_uses_stable_target_screen_or_screen_name(self):
        """Must read targetScreen or screenName anchored to win.modelData."""
        self.assertIn("readonly property var targetScreen: win.modelData", self.content)
        self.assertIn("readonly property string screenName:", self.content)

    def test_reloads_on_visible_changed(self):
        """When visibility toggles back to true, win.load() must be triggered."""
        self.assertIn("onVisibleChanged: if (visible) win.load()", self.content)

    def test_checks_wallpaper_service_covered(self):
        """Layer must yield when wallpaper is covered by live wallpaper."""
        self.assertIn("!WallpaperService.covered(", self.content)


class WallpaperServiceRegressionTest(unittest.TestCase):
    """Verifies WallpaperService.qml covered logic and thumbnail management."""

    def setUp(self):
        self.service_file = MIZU_DIR / "services/WallpaperService.qml"
        self.assertTrue(self.service_file.is_file(), f"missing {self.service_file}")
        self.content = self.service_file.read_text(encoding="utf-8")

    def test_covered_requires_l2d_service_running(self):
        """covered() must verify L2dService.running is true so stopped Live2D never blocks static wallpaper."""
        self.assertIn("L2dService.running &&", self.content)

    def test_defines_shared_thumbs(self):
        """WallpaperService must provide a shared thumbs map for picker components."""
        self.assertIn("property var thumbs:", self.content)
        self.assertIn("function loadThumbs()", self.content)
        self.assertIn("function sweepThumbs()", self.content)


class L2dServiceSafetyTest(unittest.TestCase):
    """Verifies L2dService.qml resets liveScreens on stop and error states."""

    def setUp(self):
        self.l2d_file = MIZU_DIR / "services/L2dService.qml"
        self.assertTrue(self.l2d_file.is_file(), f"missing {self.l2d_file}")
        self.content = self.l2d_file.read_text(encoding="utf-8")

    def test_stop_cleans_live_screens(self):
        """Stopping L2dService must immediately clear WallpaperService.liveScreens."""
        self.assertIn("WallpaperService.liveScreens = []", self.content)

    def test_bundled_fallbacks_and_catalog_parsing(self):
        """L2dService must provide bundled fallbacks for dotfiles importers and robust parsing."""
        self.assertIn("readonly property string bundledScriptsDir: Directories.script(\"l2d\")", self.content)
        self.assertIn("readonly property string bundledMappingPath: Directories.shell + \"/data/l2d_mapping.json\"", self.content)
        self.assertIn("function parseCatalog(raw)", self.content)
        self.assertIn("function ensureCatalogLoaded()", self.content)
        # Verify bundled resources exist in the tree
        data_file = MIZU_DIR / "data/l2d_mapping.json"
        self.assertTrue(data_file.is_file(), f"missing bundled mapping {data_file}")
        script_file = MIZU_DIR / "scripts/l2d/fetch-model.sh"
        self.assertTrue(script_file.is_file(), f"missing bundled script {script_file}")


class SettingsPicturesTest(unittest.TestCase):
    """Settings browse the wallpapers and the Live2D characters in one paged grid."""

    def read(self, name):
        return (MIZU_DIR / "modules/mizu/settings" / name).read_text(encoding="utf-8")

    def test_wallpapers_have_search_folders_and_a_grid(self):
        src = self.read("BlockWallpapers.qml")
        self.assertIn("Tìm theo tên ảnh", src)
        self.assertIn("WallpaperService.setFolder(", src)
        self.assertIn("BlockPictures {", src)
        self.assertIn("WallpaperService.setWallpaper(", src)

    def test_the_grid_shows_twelve_a_page_and_keeps_its_size(self):
        src = self.read("BlockPictures.qml")
        self.assertIn("readonly property int perPage: 12", src)
        self.assertIn("implicitHeight: rows * (cellH + 12)", src)
        self.assertIn("ClippingRectangle {", src)

    def test_characters_use_the_same_grid(self):
        self.assertIn("BlockPictures {", self.read("BlockModels.qml"))


class PaginationAndFilterLogicTest(unittest.TestCase):
    """Pure algorithmic unit tests verifying pagination math and search filtering."""

    def calculate_page_count(self, total_items, per_page):
        return max(1, math.ceil(total_items / per_page))

    def test_page_count_calculations(self):
        self.assertEqual(self.calculate_page_count(0, 12), 1)
        self.assertEqual(self.calculate_page_count(1, 12), 1)
        self.assertEqual(self.calculate_page_count(12, 12), 1)
        self.assertEqual(self.calculate_page_count(13, 12), 2)
        self.assertEqual(self.calculate_page_count(24, 12), 2)
        self.assertEqual(self.calculate_page_count(25, 12), 3)

    def test_filter_matching(self):
        wallpapers = [
            "/home/user/Pictures/Wallpapers/anime/miku.png",
            "/home/user/Pictures/Wallpapers/landscape/mountain_sunset.jpg",
            "/home/user/Pictures/Wallpapers/cyberpunk/neon_city.webp",
        ]
        query = "mOuNtAin"
        filtered = [f for f in wallpapers if query.lower() in f.split("/")[-1].lower()]
        self.assertEqual(filtered, ["/home/user/Pictures/Wallpapers/landscape/mountain_sunset.jpg"])

        query_empty = "   "
        q_norm = query_empty.strip().lower()
        filtered_all = wallpapers if not q_norm else [f for f in wallpapers if q_norm in f.split("/")[-1].lower()]
        self.assertEqual(filtered_all, wallpapers)


if __name__ == "__main__":
    unittest.main()
