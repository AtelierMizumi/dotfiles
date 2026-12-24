import QtQuick
import qs.modules.common.glass

// Glass v3 polkit password prompt card.
// Pure UI: PolkitPrompt.qml feeds properties and connects `submitted` / `cancelled`.
Item {
    id: root

    property string message: ""
    property string prompt: "Password"
    property bool passwordMode: true
    property bool interactionAvailable: true
    property bool failed: false

    signal submitted(string text)
    signal cancelled()

    readonly property real pad: 26

    width: 420
    height: col.implicitHeight + pad * 2

    property bool shown: false
    opacity: shown ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 150 } }

    focus: true
    Keys.onEscapePressed: root.cancelled()

    function trySubmit() {
        if (root.interactionAvailable)
            root.submitted(input.text)
    }

    onInteractionAvailableChanged: {
        if (interactionAvailable) {
            input.text = ""
            input.forceActiveFocus()
        }
    }

    Component.onCompleted: {
        shown = true
        input.forceActiveFocus()
    }

    GlassPane {
        anchors.fill: parent
        deep: true
        radius: Glass.radiusCard
    }

    Column {
        id: col
        x: root.pad
        y: root.pad
        width: parent.width - root.pad * 2
        spacing: 16

        Row {
            spacing: 14

            Rectangle {
                id: badge
                width: 46
                height: 46
                radius: 23
                color: root.failed ? Qt.alpha(Glass.red, 0.28) : Glass.fill

                GlassIcon {
                    anchors.centerIn: parent
                    size: 24
                    name: root.failed ? "lock_open" : "lock"
                    color: root.failed ? Glass.warnInk : Glass.ink
                }
            }

            Column {
                anchors.verticalCenter: badge.verticalCenter
                width: col.width - badge.width - 14
                spacing: 3

                GlassText {
                    width: parent.width
                    size: Glass.textTitle
                    strong: true
                    elide: Text.ElideRight
                    text: Glass.t("Authentication Required", "Yêu cầu xác thực")
                }

                GlassText {
                    width: parent.width
                    visible: root.message !== ""
                    textFormat: Text.PlainText
                    text: root.message
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    size: Glass.textSmall
                    soft: true
                }
            }
        }

        Rectangle {
            id: field
            width: parent.width
            height: 46
            radius: 23
            color: root.failed ? Qt.alpha(Glass.red, 0.28) : Glass.fill
            Behavior on color { ColorAnimation { duration: Glass.fadeMs } }
            opacity: root.interactionAvailable ? 1 : 0.6

            GlassText {
                anchors.verticalCenter: parent.verticalCenter
                x: 16
                width: parent.width - 32
                elide: Text.ElideRight
                visible: input.text === ""
                text: root.prompt
                soft: true
            }

            TextInput {
                id: input
                anchors.verticalCenter: parent.verticalCenter
                x: 16
                width: parent.width - 32
                clip: true
                enabled: root.interactionAvailable
                echoMode: root.passwordMode ? TextInput.Password : TextInput.Normal
                passwordCharacter: "●"
                color: Glass.ink
                selectionColor: Glass.blue
                selectedTextColor: Glass.ink
                font.family: Glass.font
                font.pixelSize: Glass.textSize
                onAccepted: root.trySubmit()
            }
        }

        // Its place is kept while there is nothing to say, so a wrong password does not change the box.
        GlassText {
            width: parent.width
            height: 20
            opacity: root.failed ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Glass.fadeMs } }
            verticalAlignment: Text.AlignVCenter
            size: Glass.textSmall
            strong: true
            color: Glass.warnInk
            text: Glass.t("That password is not right. Try again.", "Mật khẩu chưa đúng, thử lại nhé.")
        }

        Row {
            anchors.right: parent.right
            spacing: 10

            Rectangle {
                id: cancelBtn
                width: 118
                height: 42
                radius: 21
                color: cancelArea.containsMouse ? Glass.fillHover : Glass.fill
                opacity: cancelArea.pressed ? 0.85 : 1
                Behavior on color { ColorAnimation { duration: 120 } }

                GlassText {
                    anchors.centerIn: parent
                    strong: true
                    text: Glass.t("Cancel", "Huỷ")
                }
                MouseArea {
                    id: cancelArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.cancelled()
                }
            }

            Rectangle {
                id: unlockBtn
                width: 118
                height: 42
                radius: 21
                color: Glass.active
                enabled: root.interactionAvailable
                opacity: enabled ? (unlockArea.pressed ? 0.85 : 1) : 0.45

                GlassText {
                    anchors.centerIn: parent
                    strong: true
                    text: Glass.t("Unlock", "Mở khoá")
                    color: Glass.activeInk
                }
                MouseArea {
                    id: unlockArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.trySubmit()
                }
            }
        }
    }
}
