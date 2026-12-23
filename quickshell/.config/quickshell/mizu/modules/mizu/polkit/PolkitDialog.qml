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

    readonly property real pad: 22

    width: 420
    height: col.implicitHeight + pad * 2

    property bool shown: false
    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.94
    Behavior on opacity { NumberAnimation { duration: 150 } }
    Behavior on scale {
        NumberAnimation {
            duration: 240
            easing.type: Easing.OutBack
            easing.overshoot: 1.4
        }
    }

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
        continuous: false
        radius: 28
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
            radius: 16
            color: Glass.fill
            border.width: root.failed ? 1.5 : 1
            border.color: root.failed ? Glass.red : Glass.rim
            opacity: root.interactionAvailable ? 1 : 0.6
            Behavior on border.color { ColorAnimation { duration: 150 } }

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

        Rectangle {
            visible: root.failed
            width: parent.width
            height: visible ? 34 : 0
            radius: 12
            color: Qt.alpha(Glass.red, 0.24)

            Row {
                anchors.centerIn: parent
                spacing: 8

                GlassIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    size: 18
                    name: "error"
                    color: Glass.warnInk
                }

                GlassText {
                    anchors.verticalCenter: parent.verticalCenter
                    size: Glass.textSmall
                    strong: true
                    color: Glass.warnInk
                    text: Glass.t("Sorry, that didn't work. Try again.", "Mật khẩu chưa đúng, thử lại nhé.")
                }
            }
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
