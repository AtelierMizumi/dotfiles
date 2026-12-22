import QtQuick
import qs.modules.common.widgets

// The home screen: the tall clock with OnePlus' red 1, the eight apps used most after the four in the dock, and search.
Item {
    id: root

    required property var phone
    property string clock: ""
    property string day: ""
    signal launched(var app)
    signal searchRequested()

    readonly property var entries: phone.appSource ? phone.appSource.entries : []

    OneText {
        y: 74
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.day
        size: 17
        font.weight: Font.Medium
    }

    Row {
        y: 88
        height: 214
        anchors.horizontalCenter: parent.horizontalCenter

        Repeater {
            model: root.clock.split("")

            Text {
                required property string modelData

                text: modelData
                color: modelData === "1" ? OneLook.one : OneLook.ink
                height: 214
                verticalAlignment: Text.AlignVCenter
                font { family: OneLook.tall; pixelSize: 118; weight: Font.Medium }
                transform: Scale { origin.y: 107; yScale: 1.85 }
            }
        }
    }

    Grid {
        x: 14
        y: 440
        columns: 4
        rowSpacing: 24

        Repeater {
            model: root.entries.slice(4, 12)

            OneApp {
                required property var modelData
                entry: modelData
                appSource: root.phone.appSource
                onLaunched: app => root.launched(app)
            }
        }
    }

    OneGlass {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 740
        width: 118
        height: 34
        radius: 17
        onTapped: root.searchRequested()

        Row {
            anchors.centerIn: parent
            spacing: 6
            MaterialIcon { name: "search"; size: 17; color: OneLook.ink }
            OneText { text: OneLook.t("Search", "Tìm kiếm"); size: 13 }
        }
    }

    Row {
        x: 14
        y: 800

        Repeater {
            model: root.entries.slice(0, 4)

            OneApp {
                required property var modelData
                entry: modelData
                appSource: root.phone.appSource
                named: false
                onLaunched: app => root.launched(app)
            }
        }
    }
}
