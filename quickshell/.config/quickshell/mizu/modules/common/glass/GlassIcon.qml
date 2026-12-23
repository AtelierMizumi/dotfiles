import QtQuick

// One icon: Material Symbols Rounded, filled, one weight. `size` is the box; keep it at 20 or more, below that the
// glyphs lose their shape.
Text {
    property string name: ""
    property int size: 20
    property real weight: 500

    width: size
    height: size
    text: name
    color: Glass.ink
    textFormat: Text.PlainText
    renderType: Text.NativeRendering
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    font.family: "Material Symbols Rounded"
    font.pixelSize: size
    font.variableAxes: ({ "FILL": 1, "wght": weight, "opsz": Math.max(20, Math.min(48, size)), "GRAD": 0 })
}
