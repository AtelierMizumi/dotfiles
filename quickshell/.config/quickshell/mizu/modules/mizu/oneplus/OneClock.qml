import QtQuick

// A large clock with OnePlus' red 1. The letters keep their own proportions: for a bigger clock raise `size`, never scale it.
Row {
    id: root

    property string text: ""
    property real size: 44
    property int weight: Font.Medium
    spacing: -Math.round(size * 0.025)
    baselineOffset: digits.count > 0 ? digits.itemAt(0).baselineOffset : 0

    Repeater {
        id: digits
        model: root.text.split("")

        Text {
            required property string modelData

            text: modelData
            textFormat: Text.PlainText
            color: modelData === "1" ? OneLook.one : OneLook.ink
            font { family: OneLook.clock; pixelSize: root.size; weight: root.weight }
        }
    }
}
