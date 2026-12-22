"""Structural and regression checks for notification popup auto-hide guards."""

import re
import unittest
from pathlib import Path

SHELL = Path(__file__).resolve().parent.parent / "quickshell/.config/quickshell/mizu"
POPUP_DIR = SHELL / "modules/mizu/notificationPopup"


class NotificationPopupAutoHideTest(unittest.TestCase):
    def test_notification_source_uses_popup_timer_and_releases_holds(self):
        src = (SHELL / "services/NotificationSource.qml").read_text(encoding="utf-8")
        self.assertIn('import "../modules/common/functions/NotificationPopupTimer.js" as PT', src)
        self.assertIn("PopupPolicy.readMs(", src)
        self.assertIn("PT.setHold(", src)
        self.assertIn("PT.stepTick(", src)
        self.assertIn("function releasePopupHolds()", src)
        self.assertIn("PT.releaseAllHolds(", src)
        self.assertRegex(src, r"onPopupsSuppressedChanged\s*:[\s\S]*releasePopupHolds\(\)")

    def test_notification_popup_guards_target_monitor_and_hidden_windows(self):
        src = (POPUP_DIR / "NotificationPopup.qml").read_text(encoding="utf-8")
        self.assertIn("readonly property bool isTargetMonitor:", src)
        self.assertIn("win.isTargetMonitor", src)
        self.assertRegex(src, r"if\s*\(\s*!win\.isTargetMonitor[\s\S]*notices\.clear\(\)")
        self.assertIn("if (!win.visible)", src)
        self.assertIn("notices.remove(i)", src)
        self.assertRegex(src, r"onVisibleChanged\s*:[\s\S]*releasePopupHolds\(\)")
        self.assertIn("onPopupsSuppressedChanged", src)
        self.assertIn("onPopupMonitorChanged", src)

    def test_notification_popup_card_releases_hover_and_starts_stuck_timer_on_leave(self):
        src = (POPUP_DIR / "NotificationPopupCard.qml").read_text(encoding="utf-8")
        self.assertIn("function beginLeave()", src)
        self.assertRegex(src, r"onLeavingChanged\s*:[\s\S]*beginLeave\(\)")
        self.assertRegex(src, r"Component\.onCompleted\s*:[\s\S]*beginLeave\(\)")
        self.assertRegex(src, r"Component\.onDestruction\s*:[\s\S]*hoverToggled\(false\)")
        self.assertRegex(src, r"beginLeave\(\)[\s\S]*hoverToggled\(false\)")
        self.assertRegex(src, r"beginLeave\(\)[\s\S]*stuck\.restart\(\)")

    def test_notification_text_is_never_rendered_as_markup(self):
        # clean() decodes entities after stripping tags, so "&lt;img ...&gt;" from an app would come back as a tag.
        pattern = r"^\s*text: (?:card|alertCard\.e !== null \? alertCard\.e)\.(?:app|title|body)\b"
        for name in ("notificationPopup/NotificationPopupCard.qml", "quickPanel/NotificationCard.qml",
                     "quickPanel/QuickPanelHeadsUp.qml"):
            lines = (SHELL / "modules/mizu" / name).read_text(encoding="utf-8").splitlines()
            hits = [i for i, line in enumerate(lines) if re.match(pattern, line)]
            self.assertEqual(len(hits), 3, name)
            for i in hits:
                self.assertEqual(lines[i - 1].strip(), "textFormat: Text.PlainText", f"{name}:{i + 1}")


if __name__ == "__main__":
    unittest.main()
