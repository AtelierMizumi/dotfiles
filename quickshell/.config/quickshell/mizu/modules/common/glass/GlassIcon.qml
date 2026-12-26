import QtQuick
import Quickshell
import "PhoneIcons.js" as PhoneIcons

// One icon, by its Material Symbols name. `size` is the box; keep it at 20 or more, below that the glyphs lose their shape.
//
// Material Symbols Rounded, filled, drawn natively. A window that draws its content scaled (`scaledText`, the OnePlus
// phone) gets MingCute's filled icons as Qt's distance fields: native glyphs fray when resampled, and Material's variable
// font keeps its counters under patches at FILL 1, which a distance field shows as cracks. A name MingCute's font lacks
// stays Material, drawn natively. MingCute is Apache-2.0: assets/phone-icons/LICENSE-mingcute.txt.
Text {
    id: root

    property string name: ""
    property int size: 20
    property real weight: 500
    readonly property bool scaledText: QsWindow.window !== null && QsWindow.window.scaledText === true
    readonly property string glyph: scaledText && Glass.phoneIcons !== "" ? PhoneIcons.glyphs[name] ?? "" : ""

    width: size
    height: size
    text: glyph !== "" ? glyph : name
    color: Glass.ink
    textFormat: Text.PlainText
    renderType: scaledText && glyph !== "" ? Text.QtRendering : Text.NativeRendering
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    font.family: glyph !== "" ? Glass.phoneIcons : "Material Symbols Rounded"
    font.pixelSize: size
    font.variableAxes: glyph !== "" ? ({}) : ({ "FILL": 1, "wght": weight, "opsz": Math.max(20, Math.min(48, size)), "GRAD": 0 })
}
