import QtQuick

// The login screen, drawn like the shell's lockscreen (LockGlass.qml) with nothing but QtQuick: SDDM runs it before any
// session, as its own user. The wallpaper arrives blurred, so nothing here needs a shader.
// Try it without logging out: sddm-greeter-qt6 --test-mode --theme sddm/mizu
Rectangle {
    id: root

    width: 1920
    height: 1080
    color: config.Base || "#14202e"

    readonly property bool vi: String(config.Vietnamese) !== "false"
    readonly property bool h24: String(config.Clock24h) !== "false"
    readonly property color ink: "#ffffff"
    readonly property color soft: Qt.rgba(0.91, 0.94, 1, 0.86)
    readonly property color fill: Qt.rgba(0.81, 0.87, 1, 0.16)
    readonly property color fillHover: Qt.rgba(0.81, 0.87, 1, 0.28)
    readonly property color pane: Qt.rgba(0.05, 0.08, 0.12, 0.62)
    readonly property color rim: Qt.rgba(0.87, 0.92, 1, 0.4)
    readonly property color red: "#e2302b"
    readonly property color warn: "#ffb1ad"
    readonly property string sans: "Adwaita Sans"
    readonly property real unit: Math.max(0.6, Math.min(width / 1920, height / 1080))

    property int user: Math.max(0, userModel.lastIndex)
    property int session: Math.max(0, sessionModel.lastIndex)
    property bool failed: false
    property bool busy: false
    property string armed: ""               // the power key waiting for its second press
    property date now: new Date()

    function t(english, vietnamese) { return vi ? vietnamese : english }
    function userData(role) { return userModel.data(userModel.index(root.user, 0), role) || "" }
    readonly property string login: userModel.count > 0 ? userData(Qt.UserRole + 1) : userModel.lastUser
    readonly property string shownName: userModel.count > 0 ? (userData(Qt.UserRole + 2) || login) : login

    function enter() {
        if (busy || field.text === "")
            return
        busy = true
        failed = false
        sddm.login(root.login, field.text, root.session)
    }
    function power(what) {
        if (armed !== what) {
            armed = what
            disarm.restart()
            return
        }
        what === "off" ? sddm.powerOff() : sddm.reboot()
    }
    Timer { id: disarm; interval: 4000; onTriggered: root.armed = "" }
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false
            root.failed = true
            field.text = ""
            field.forceActiveFocus()
            shake.restart()
        }
    }

    Image {
        anchors.fill: parent
        source: config.Background ? Qt.resolvedUrl(config.Background) : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    component Txt: Text {
        color: root.ink
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font { family: root.sans; pixelSize: 15; weight: Font.Medium }
    }
    component Icon: Text {
        property int size: 22
        color: root.ink
        font { family: "Material Symbols Rounded"; pixelSize: size; variableAxes: ({ "FILL": 1, "wght": 500, "opsz": 24 }) }
    }
    component Key: Rectangle {
        id: key
        property string icon: ""
        property string label: ""
        property bool lit: false
        signal tapped()
        width: 44
        height: 44
        radius: 22
        color: lit ? root.ink : (area.containsMouse || activeFocus ? root.fillHover : root.fill)
        scale: area.pressed ? 0.93 : 1
        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        activeFocusOnTab: true
        Keys.onReturnPressed: tapped()
        Keys.onSpacePressed: tapped()
        Icon { anchors.centerIn: parent; text: key.icon; color: key.lit ? "#2060ea" : root.ink }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: key.tapped() }
        Accessible.role: Accessible.Button
        Accessible.name: key.label
    }

    Item {
        id: stage
        width: root.width / root.unit
        height: root.height / root.unit
        scale: root.unit
        transformOrigin: Item.TopLeft

        MouseArea { anchors.fill: parent; onPressed: { sessions.visible = false; field.forceActiveFocus() } }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(stage.height * 0.17)
            spacing: 4
            Row {
                id: time
                anchors.horizontalCenter: parent.horizontalCenter
                readonly property string digits: Qt.formatTime(root.now, root.h24 ? "HH:mm" : "h:mm AP").replace(/ .*/, "")
                Repeater {
                    model: time.digits.length
                    Text {
                        required property int index
                        readonly property string sign: time.digits.charAt(index)
                        width: sign === ":" ? 52 : 104
                        height: 184
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: sign
                        color: sign === "1" ? "#ff5148" : root.ink
                        font { family: root.sans; pixelSize: 180; variableAxes: ({ "wght": 240, "opsz": 32 }) }
                    }
                }
            }
            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                font.pixelSize: 22
                text: root.vi
                    ? ["Chủ nhật", "Thứ Hai", "Thứ Ba", "Thứ Tư", "Thứ Năm", "Thứ Sáu", "Thứ Bảy"][root.now.getDay()] + ", " + root.now.getDate() + " tháng " + (root.now.getMonth() + 1)
                    : Qt.locale("en_GB").toString(root.now, "dddd, d MMMM")
            }
        }

        // ===== who =====
        Row {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: box.top; bottomMargin: 16 }
            height: 44
            spacing: 10
            Key {
                visible: userModel.count > 1
                icon: "chevron_left"; label: root.t("Previous user", "Người trước")
                onTapped: root.user = (root.user + userModel.count - 1) % userModel.count
            }
            Txt { anchors.verticalCenter: parent.verticalCenter; text: root.shownName; font { pixelSize: 19; weight: Font.DemiBold } }
            Key {
                visible: userModel.count > 1
                icon: "chevron_right"; label: root.t("Next user", "Người sau")
                onTapped: root.user = (root.user + 1) % userModel.count
            }
        }

        // ===== the field =====
        Rectangle {
            id: box
            property real shakeX: 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(stage.height * 0.62)
            width: 336
            height: 58
            radius: 29
            color: root.failed ? Qt.alpha(root.red, 0.5) : root.pane
            border { width: 1; color: root.rim }
            transform: Translate { x: box.shakeX }
            SequentialAnimation {
                id: shake
                NumberAnimation { target: box; property: "shakeX"; to: -6; duration: 45 }
                NumberAnimation { target: box; property: "shakeX"; to: 6; duration: 60 }
                NumberAnimation { target: box; property: "shakeX"; to: -4; duration: 55 }
                NumberAnimation { target: box; property: "shakeX"; to: 0; duration: 45 }
            }

            Icon {
                x: 18
                anchors.verticalCenter: parent.verticalCenter
                color: root.failed ? root.warn : root.soft
                text: root.busy ? "hourglass_top" : (root.failed ? "error" : "lock")
            }
            Txt { x: 52; anchors.verticalCenter: parent.verticalCenter; visible: field.text === ""; color: root.soft; text: root.t("Enter password", "Nhập mật khẩu") }
            TextInput {
                id: field
                anchors { left: parent.left; leftMargin: 52; right: go.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                clip: true
                focus: true
                enabled: !root.busy
                echoMode: TextInput.Password
                passwordCharacter: "●"
                color: root.ink
                selectionColor: "#2060ea"
                font { family: root.sans; pixelSize: 13; letterSpacing: 4 }
                onTextEdited: root.failed = false
                onAccepted: root.enter()
                Accessible.name: root.t("Password", "Mật khẩu")
            }
            Key {
                id: go
                anchors { right: parent.right; rightMargin: 7; verticalCenter: parent.verticalCenter }
                icon: "arrow_forward"; label: root.t("Log in", "Đăng nhập")
                lit: field.text !== ""
                onTapped: root.enter()
            }
        }
        Txt {
            anchors { horizontalCenter: parent.horizontalCenter; top: box.bottom; topMargin: 14 }
            font { pixelSize: 13; weight: Font.DemiBold }
            color: root.failed || keyboard.capsLock ? root.warn : root.soft
            text: root.failed ? root.t("That password is not right", "Mật khẩu chưa đúng")
                : keyboard.capsLock ? root.t("Caps Lock is on", "Đang bật Caps Lock")
                : root.armed === "off" ? root.t("Press again to shut down", "Bấm lần nữa để tắt máy")
                : root.armed === "restart" ? root.t("Press again to restart", "Bấm lần nữa để khởi động lại") : ""
        }

        // ===== which session =====
        Rectangle {
            id: sessions
            visible: false
            anchors { left: picker.left; bottom: picker.top; bottomMargin: 10 }
            width: 300
            height: list.height + 16
            radius: 30
            color: Qt.rgba(0.05, 0.08, 0.12, 0.92)
            border { width: 1; color: root.rim }
            Column {
                id: list
                x: 8; y: 8
                width: parent.width - 16
                Repeater {
                    model: sessionModel
                    Rectangle {
                        id: choice
                        required property int index
                        required property string name
                        readonly property bool on: index === root.session
                        width: list.width
                        height: 44
                        radius: 22
                        color: on ? root.ink : (over.containsMouse ? root.fillHover : "transparent")
                        Txt { x: 16; width: parent.width - 32; anchors.verticalCenter: parent.verticalCenter; text: choice.name; color: choice.on ? "#0f1b3d" : root.ink }
                        MouseArea {
                            id: over
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: { root.session = choice.index; sessions.visible = false; field.forceActiveFocus() }
                        }
                    }
                }
            }
        }
        Rectangle {
            id: picker
            readonly property string chosen: sessionModel.data(sessionModel.index(root.session, 0), Qt.UserRole + 4) || root.t("Session", "Phiên")
            anchors { left: parent.left; leftMargin: 28; bottom: parent.bottom; bottomMargin: 24 }
            width: label.width + 62
            height: 44
            radius: 22
            color: pick.containsMouse || activeFocus ? root.fillHover : root.fill
            activeFocusOnTab: true
            function open() { sessions.visible = !sessions.visible }
            Keys.onReturnPressed: open()
            Keys.onSpacePressed: open()
            Keys.onUpPressed: root.session = Math.max(0, root.session - 1)
            Keys.onDownPressed: root.session = Math.min(sessionModel.rowCount() - 1, root.session + 1)
            Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; text: "desktop_windows"; size: 20 }
            Txt { id: label; x: 44; width: Math.min(implicitWidth, 240); anchors.verticalCenter: parent.verticalCenter; text: picker.chosen }
            MouseArea { id: pick; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: picker.open() }
            Accessible.role: Accessible.ComboBox
            Accessible.name: root.t("Session", "Phiên") + ": " + chosen
        }

        Row {
            anchors { right: parent.right; rightMargin: 28; bottom: parent.bottom; bottomMargin: 24 }
            spacing: 8
            Key { visible: sddm.canSuspend; icon: "bedtime"; label: root.t("Sleep", "Ngủ"); onTapped: sddm.suspend() }
            Key { visible: sddm.canReboot; icon: "restart_alt"; label: root.t("Restart", "Khởi động lại"); lit: root.armed === "restart"; onTapped: root.power("restart") }
            Key { visible: sddm.canPowerOff; icon: "power_settings_new"; label: root.t("Shut down", "Tắt máy"); lit: root.armed === "off"; onTapped: root.power("off") }
        }
    }

    Component.onCompleted: field.forceActiveFocus()
}
