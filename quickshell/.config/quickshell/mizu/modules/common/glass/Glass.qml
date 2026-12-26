pragma Singleton
import QtQuick
import Quickshell
import qs.services
import qs.modules.common
import "TintMath.js" as T
import "MotionMath.js" as Motion

// The one look of the shell: tinted glass, white for "on", and how things move. The rules behind the numbers are in
// docs/superpowers/specs/2026-12-23-mizu-v3-design.md. Colours lean on the wallpaper through Tokens; ink stays light in
// both modes, because the glass is dark in both.
Singleton {
    id: root

    // ===== icons of the phone (GlassIcon) =====
    readonly property string phoneIcons: phoneIconFont.status === FontLoader.Ready ? phoneIconFont.name : ""
    FontLoader { id: phoneIconFont; source: Qt.resolvedUrl("../../../assets/phone-icons/mingcute-fill.ttf") }

    // ===== surfaces =====
    readonly property color base: {
        const c = T.base(Tokens.barHousing.r, Tokens.barHousing.g, Tokens.barHousing.b)
        return Qt.rgba(c[0], c[1], c[2], 1)
    }
    readonly property real wallLightness: Tokens.data.analysis?.L ?? 50
    readonly property real restAlpha: T.alpha(root.wallLightness, false)
    readonly property real deepAlpha: T.alpha(root.wallLightness, true)
    readonly property color tint: Qt.alpha(root.base, root.restAlpha)
    readonly property color tintDeep: Qt.alpha(root.base, root.deepAlpha)
    readonly property color rim: Qt.rgba(0.87, 0.92, 1, 0.62)
    readonly property color fill: Qt.rgba(0.81, 0.87, 1, 0.14)          // a control at rest
    readonly property color fillHover: Qt.rgba(0.81, 0.87, 1, 0.24)
    readonly property color track: root.fillHover                       // the empty part of a bar or switch

    // ===== ink and state =====
    readonly property color ink: "#ffffff"
    readonly property color inkSoft: Qt.rgba(0.91, 0.94, 1, 0.86)
    readonly property color active: "#ffffff"                           // the disc of a control that is on
    readonly property color activeInk: "#0f1b3d"                        // text on it
    readonly property color blue: "#2060ea"
    readonly property color amber: "#d97a00"                            // light and warmth
    readonly property color red: "#e2302b"                              // silence, and what cannot be undone
    readonly property color activeSoft: "#465275"                       // the second line on it
    readonly property color switchOn: "#3b82f6"
    readonly property color warnInk: "#ffb1ad"                          // red, but readable on the glass
    readonly property color clockOne: "#ff5148"
    readonly property color sun: "#ffd05a"                              // the sun in a weather icon
    readonly property color vinyl: "#10131a"                            // the record of DiscFace
    readonly property color groove: "#1b1f29"

    readonly property var marks: ["#7fb2ff", "#7fe0c3", "#ffd05a", "#ff9d97", "#cfa9ff"]      // calendar entries
    readonly property var notes: ({ yellow: "#8a5d00", pink: "#96305f", mint: "#17705a", cyan: "#1a628f", lavender: "#5f4299", peach: "#9a4526" })      // sticky notes, deep enough for white text

    // ===== shape and type =====
    readonly property real radiusCard: 38
    readonly property real radiusPanel: 40
    readonly property real radiusRow: 18
    readonly property real power: 2.6
    readonly property string font: "Adwaita Sans"
    readonly property int textSize: 15
    readonly property int textSmall: 13
    readonly property int textTitle: 19

    // ===== motion: only ever the answer to something the user did =====
    readonly property int openMs: 520
    readonly property int closeMs: 240
    readonly property int fadeMs: 220
    readonly property int pressMs: 120
    readonly property int holdMs: 380
    readonly property int bounceMs: 340
    readonly property bool reduced: SettingsService.flag("motion.reduced")
    readonly property var give: Motion.level(SettingsService.get("motion.bounce"), root.reduced)
    readonly property real overshoot: root.give.panel                   // panels and cards
    readonly property real bounce: root.give.bounce                     // small controls, and whatever the hand lets go of
    readonly property real pressed: 1 - root.give.squash                // the scale of a control under the finger
    readonly property real rubber: root.give.rubber                     // 0: things stop dead at their end

    // Where something dragged to `at` is drawn when it belongs between `low` and `high`.
    function pull(at, low, high, limit) { return Motion.pull(at, low, high, limit, root.rubber) }

    function t(english, vietnamese) {
        return SettingsService.get("system.language") !== "en" ? vietnamese : english
    }
}
