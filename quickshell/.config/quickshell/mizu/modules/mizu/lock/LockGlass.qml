import Quickshell
import QtQuick
import QtQuick.Effects
import qs.services
import qs.modules.common.glass
import qs.modules.common.widgets
import qs.modules.mizu.oneplus

// The lockscreen: the desktop's clock over the blurred wallpaper, one field, and the keys for sleep and power.
// niri cannot blur behind a lock surface, so it blurs its own picture.
// Same interface as LockSurface.qml and LockCalendar.qml: context, uiScale, screenName, wallpaperReady.
Item {
    id: root

    required property var context
    property real uiScale: 1
    property string screenName: ""

    readonly property string wallpaperFile: WallpaperService.lockPathFor(root.screenName)
    readonly property string imageUrl: wallpaperFile && wallpaperFile !== ""
        ? (wallpaperFile.startsWith("file://") ? wallpaperFile : "file://" + wallpaperFile)
        : ""
    readonly property bool wallpaperReady: bg.status !== Image.Loading

    readonly property bool use24h: SettingsService.flag("time.use24h")
    readonly property string timeText: root.use24h
        ? Qt.formatDateTime(clock.date, "HH:mm")
        : Qt.formatDateTime(clock.date, "h:mm")
    readonly property string ampmText: root.use24h ? "" : Qt.formatDateTime(clock.date, "AP")
    readonly property bool failed: root.context.failureText !== ""
    readonly property int dotCount: Math.min(14, root.context.currentText.length)      // as many as the field has room for
    readonly property bool redWall: Glass.base.hslSaturation > 0.25 && (Glass.base.hslHue < 0.09 || Glass.base.hslHue > 0.91)

    focus: true

    SystemClock { id: clock; precision: SystemClock.Minutes }
    BatterySource { id: battery }
    MediaSource { id: media }

    function submitOrSleep(ctrl) {
        if (ctrl)
            root.context.sleep()
        else
            root.context.tryUnlock()
    }

    Keys.onPressed: event => {
        root.context.ctrlHeld = event.key === Qt.Key_Control || (event.modifiers & Qt.ControlModifier) !== 0
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.submitOrSleep((event.modifiers & Qt.ControlModifier) !== 0)
            event.accepted = true
            return
        }
        if (event.key === Qt.Key_A && (event.modifiers & Qt.ControlModifier)) {
            root.context.selectAll()
            event.accepted = true
            return
        }
        if (event.key === Qt.Key_Delete) {
            if (root.context.allSelected)
                root.context.backspace()
            event.accepted = true
            return
        }
        if (event.key === Qt.Key_Backspace) {
            if (event.modifiers & Qt.ControlModifier)
                root.context.clearText()
            else
                root.context.backspace()
            event.accepted = true
            return
        }
        if (event.key === Qt.Key_Escape || (event.key === Qt.Key_U && (event.modifiers & Qt.ControlModifier))) {
            root.context.clearText()
            event.accepted = true
            return
        }
        const t = event.text
        if (t.length > 0 && t.charCodeAt(0) >= 32 && t.charCodeAt(0) !== 127) {
            root.context.typeText(t)
            event.accepted = true
        }
    }

    Keys.onReleased: event => {
        root.context.ctrlHeld = event.key !== Qt.Key_Control && (event.modifiers & Qt.ControlModifier) !== 0
    }

    onActiveFocusChanged: if (!root.activeFocus) root.context.ctrlHeld = false
    Component.onCompleted: root.forceActiveFocus()

    Connections {
        target: root.context
        function onFocusRequested() { root.forceActiveFocus() }
        function onFailureCountChanged() { shake.restart() }
    }

    MouseArea {
        anchors.fill: parent
        onPressed: root.forceActiveFocus()
    }

    // ===== Blurred wallpaper backdrop =====
    Rectangle {
        anchors.fill: parent
        color: Glass.base
    }

    Image {
        id: bg
        anchors.fill: parent
        source: root.imageUrl
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }

    MultiEffect {
        anchors.fill: parent
        source: bg
        visible: bg.status === Image.Ready
        blurEnabled: true
        blur: 0.72
        blurMax: 48
        saturation: -0.05
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Glass.base, 0.42)
    }

    // Everything on the picture, in design pixels.
    ScaleHost {
        anchors.fill: parent
        factor: root.uiScale

        Item {
            id: stage
            anchors.fill: parent

            // ===== the time, drawn as on the desktop =====
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round(stage.height * 0.17)
                spacing: 4

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    Repeater {
                        model: root.timeText.length
                        Text {
                            required property int index
                            readonly property string sign: root.timeText.charAt(index)
                            width: sign === ":" ? 52 : 104
                            height: 184
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: sign
                            textFormat: Text.PlainText
                            color: sign === "1" && !root.redWall ? Glass.clockOne : Glass.ink
                            font { family: Glass.font; pixelSize: 180; variableAxes: ({ "wght": 240, "opsz": 32 }) }
                        }
                    }
                }
                GlassText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: OneLook.longDay(clock.date) + (root.ampmText !== "" ? ", " + root.ampmText : "")
                    size: 22
                }
            }

            // ===== Password pill =====
            Item {
                id: authBox
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round(stage.height * 0.62)
                width: 336
                height: 58

                property real shakeX: 0
                transform: Translate { x: authBox.shakeX }

                SequentialAnimation {
                    id: shake
                    NumberAnimation { target: authBox; property: "shakeX"; to: -6; duration: 45 }
                    NumberAnimation { target: authBox; property: "shakeX"; to: 6; duration: 60 }
                    NumberAnimation { target: authBox; property: "shakeX"; to: -4; duration: 55 }
                    NumberAnimation { target: authBox; property: "shakeX"; to: 4; duration: 50 }
                    NumberAnimation { target: authBox; property: "shakeX"; to: 0; duration: 45 }
                }

                GlassPane {
                    anchors.fill: parent
                    deep: true
                    continuous: false
                    radius: height / 2
                    tint: root.failed ? Qt.alpha(Glass.red, 0.45) : Glass.tintDeep
                }

                GlassIcon {
                    id: leadIcon
                    x: 18
                    anchors.verticalCenter: parent.verticalCenter
                    size: 22
                    name: root.context.unlockInProgress ? "hourglass_top" : (root.failed ? "error" : "lock")
                    color: root.failed ? Glass.warnInk : Glass.inkSoft
                }

                GlassText {
                    anchors {
                        left: leadIcon.right
                        leftMargin: 12
                        right: actKey.left
                        rightMargin: 8
                        verticalCenter: parent.verticalCenter
                    }
                    visible: root.dotCount === 0
                    text: root.context.fprintListening
                        ? Glass.t("Touch sensor or type password", "Chạm vân tay hoặc nhập mật khẩu")
                        : Glass.t("Enter password", "Nhập mật khẩu")
                    soft: true
                    elide: Text.ElideRight
                }

                Row {
                    anchors {
                        left: leadIcon.right
                        leftMargin: 12
                        verticalCenter: parent.verticalCenter
                    }
                    visible: root.dotCount > 0
                    spacing: 7

                    Repeater {
                        model: root.dotCount
                        Rectangle {
                            width: 9
                            height: width
                            radius: width / 2
                            color: root.context.allSelected ? Glass.blue : Glass.ink
                        }
                    }
                }

                Rectangle {
                    id: actKey
                    anchors {
                        right: parent.right
                        rightMargin: 7
                        verticalCenter: parent.verticalCenter
                    }
                    width: 44
                    height: width
                    radius: width / 2
                    color: root.context.ctrlHeld ? Glass.amber : (root.dotCount > 0 ? Glass.active : Glass.fill)
                    Behavior on color { ColorAnimation { duration: 120 } }

                    GlassIcon {
                        anchors.centerIn: parent
                        size: 20
                        name: root.context.ctrlHeld ? "bedtime" : "arrow_forward"
                        color: root.context.ctrlHeld || root.dotCount > 0 ? Glass.activeInk : Glass.ink
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.submitOrSleep(root.context.ctrlHeld)
                    }
                }
            }

            GlassText {
                anchors.horizontalCenter: parent.horizontalCenter
                y: authBox.y + authBox.height + 14
                visible: root.failed || root.context.fprintMessage !== ""
                text: root.failed ? root.context.failureText : root.context.fprintMessage
                size: Glass.textSmall
                strong: true
                color: root.failed || root.context.fprintMessageIsError ? Glass.warnInk : Glass.inkSoft
            }

            // ===== Bottom status: media / battery =====
            Row {
                anchors {
                    left: parent.left
                    leftMargin: 28
                    bottom: parent.bottom
                    bottomMargin: 24
                }
                spacing: 10

                Rectangle {
                    visible: battery.available
                    height: 36
                    width: batRow.implicitWidth + 24
                    radius: height / 2
                    color: Glass.fill

                    Row {
                        id: batRow
                        anchors.centerIn: parent
                        spacing: 6
                        GlassIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            size: 18
                            name: battery.isCharging ? "battery_charging_full" : "battery_std"
                            color: battery.isLow ? Glass.warnInk : Glass.ink
                        }
                        GlassText {
                            anchors.verticalCenter: parent.verticalCenter
                            size: Glass.textSmall
                            strong: true
                            text: battery.percentage + "%"
                        }
                    }
                }

                Rectangle {
                    visible: media.present
                    height: 36
                    width: Math.min(340, mediaRow.implicitWidth + 24)
                    radius: height / 2
                    color: Glass.fill

                    Row {
                        id: mediaRow
                        anchors.centerIn: parent
                        spacing: 6
                        GlassIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            size: 18
                            name: media.playing ? "music_note" : "pause"
                        }
                        GlassText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, 280)
                            elide: Text.ElideRight
                            size: Glass.textSmall
                            text: media.title
                        }
                    }
                }
            }

            // ===== Bottom-right power controls =====
            Row {
                anchors {
                    right: parent.right
                    rightMargin: 28
                    bottom: parent.bottom
                    bottomMargin: 24
                }
                spacing: 8

                OneKey {
                    icon: "bedtime"
                    name: Glass.t("Sleep", "Ngủ")
                    onTapped: root.context.sleep()
                }
                OneKey {
                    icon: "restart_alt"
                    name: Glass.t("Restart", "Khởi động lại")
                    on: root.context.armed === "reboot"
                    onTapped: root.context.powerPress("reboot")
                }
                OneKey {
                    icon: "power_settings_new"
                    name: Glass.t("Shut down", "Tắt máy")
                    on: root.context.armed === "poweroff"
                    onTapped: root.context.powerPress("poweroff")
                }
            }
        }
    }
}
