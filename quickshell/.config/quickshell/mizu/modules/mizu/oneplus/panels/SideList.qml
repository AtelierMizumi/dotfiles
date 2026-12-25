import QtQuick
import qs.modules.common.glass
import qs.modules.common.widgets

// Rows that may come and go while the panel is open. The list is `rows` rows high from the start and stays so; what does
// not fit scrolls. `keys` is one word per row: the rows are only built again when these change, so a press or a drag
// survives new data.
Item {
    id: root

    property string keys: ""               // joined with \n
    property real rows: 4
    property int pitch: 52
    property string empty: ""
    property Component row                 // gets `key`
    readonly property var list: keys === "" ? [] : keys.split("\n")

    width: 316
    height: Math.round(rows * pitch)

    // Bring a row into view, when the panel opens.
    function reveal(key) {
        const at = list.indexOf(key)
        if (at >= 0)
            view.contentY = Math.max(0, Math.min((at + 1) * pitch - height, view.contentHeight - height))
    }

    Flickable {
        id: view
        anchors.fill: parent
        contentHeight: column.height
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        clip: true
        Column {
            id: column
            width: 316
            Repeater {
                model: root.list
                Loader {
                    required property string modelData
                    width: 316
                    height: root.pitch
                    sourceComponent: root.row
                    onLoaded: item.key = modelData
                }
            }
        }
    }
    WheelScroll { scroller: view }
    // Where one is in the list.
    Rectangle {
        visible: view.interactive
        x: 319
        y: Math.round(view.visibleArea.yPosition * root.height)
        width: 4
        height: Math.round(view.visibleArea.heightRatio * root.height)
        radius: 2
        color: Glass.track
    }
    GlassText {
        anchors.centerIn: parent
        width: 280
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        visible: root.list.length === 0
        text: root.empty
        soft: true
    }
}
