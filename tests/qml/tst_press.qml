import QtQuick
import QtTest
import "../../quickshell/.config/quickshell/mizu/modules/common/glass"

// A tap, a hold and a right click on a tile (PressArea.qml): exactly one of them, or nothing.
Item {
    width: 300
    height: 200

    PressArea { id: area; x: 50; y: 50; width: 80; height: 80; holdMs: 150 }
    SignalSpy { id: taps; target: area; signalName: "tapped" }
    SignalSpy { id: holds; target: area; signalName: "held" }

    TestCase {
        name: "Press"
        when: windowShown

        function init() { taps.clear(); holds.clear(); area.enabled = true; area.holds = true }
        function both(t, h) { compare(taps.count, t, "taps"); compare(holds.count, h, "holds") }

        function test_a_click_taps() { mouseClick(area); both(1, 0) }
        function test_a_right_click_opens() { mouseClick(area, 40, 40, Qt.RightButton); both(0, 1) }
        function test_a_hold_opens_while_still_down_and_does_not_tap() {
            mousePress(area)
            wait(260)
            both(0, 1)
            mouseRelease(area)
            wait(30)
            both(0, 1)
        }
        function test_a_press_that_leaves_does_nothing() {
            mousePress(area, 40, 40)
            mouseMove(area, 140, 40)
            wait(260)
            mouseRelease(area, 140, 40)
            both(0, 0)
        }
        function test_without_a_panel_a_long_press_is_a_tap() {
            area.holds = false
            mousePress(area)
            wait(260)
            mouseRelease(area)
            both(1, 0)
            mouseClick(area, 40, 40, Qt.RightButton)
            both(1, 0)
        }
        function test_keyboard() {
            area.forceActiveFocus()
            keyClick(Qt.Key_Space)
            both(1, 0)
            keyClick(Qt.Key_Return)
            both(2, 0)
            keyClick(Qt.Key_Space, Qt.ShiftModifier)
            both(2, 1)
        }
        function test_off_means_off() { area.enabled = false; mouseClick(area); both(0, 0) }
    }
}
