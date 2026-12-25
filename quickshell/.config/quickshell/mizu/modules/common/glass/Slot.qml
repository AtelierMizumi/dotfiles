import QtQuick

// A place for text that changes by itself. Its width comes from the widest value it can ever hold (`widest`) or from
// whoever lays it out, never from the text, so nothing around it moves when the text does.
//
//   Slot { widest: "100%"; text: SlotText.percent(cpu); align: Text.AlignRight }
//   Slot { width: 180; text: song; fades: true }
Item {
    id: root

    property string text: ""
    property string widest: ""
    property int align: Text.AlignLeft
    property int size: Glass.textSize
    property bool strong: false
    property bool soft: false
    property bool fades: false           // a new text cross-fades with the old one: for titles, not for numbers
    property color ink: soft ? Glass.inkSoft : Glass.ink

    readonly property Text shown: turn ? second : first
    property bool turn: false
    property string before: ""

    implicitWidth: Math.ceil(metrics.advanceWidth)
    implicitHeight: Math.ceil(metrics.height)

    TextMetrics { id: metrics; font: first.font; text: root.widest !== "" ? root.widest : " " }

    component Line: GlassText {
        id: line
        required property bool current
        readonly property bool tooLong: implicitWidth > root.width + 0.5

        width: root.width
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: tooLong ? Text.AlignLeft : root.align
        elide: Text.ElideNone
        clip: true
        size: root.size
        strong: root.strong
        digits: true
        color: root.ink
        opacity: current ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { enabled: root.fades; NumberAnimation { duration: Glass.fadeMs } }

        // Only for a text that does not fit; it is still, so the layer is drawn once.
        layer.enabled: tooLong && root.width > 0
        layer.effect: ShaderEffect {
            readonly property real fadeFrom: Math.max(0, 1 - 26 / Math.max(26, width))
            fragmentShader: Qt.resolvedUrl("fade.frag.qsb")
        }
    }

    Line { id: first; current: !root.turn }
    Line { id: second; current: root.turn }

    function put() {
        if (root.fades && root.shown.text !== "" && root.visible) {
            (root.turn ? first : second).text = root.text
            root.turn = !root.turn
        } else {
            root.shown.text = root.text
        }
    }
    onTextChanged: put()
    Component.onCompleted: put()
}
