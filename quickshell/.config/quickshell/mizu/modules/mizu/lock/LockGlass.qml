import Quickshell
import QtQuick
import QtQuick.Effects
import qs.services
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// Glass v3 lockscreen: blurred wallpaper, clean OnePlus-style clock & date,
// centered glass password pill, and subtle power/status controls.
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
    readonly property int dotCount: Math.min(20, root.context.currentText.length)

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

    // ===== Clock & date (centered upper half) =====
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(root.height * 0.22)
        spacing: 8

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8

            OneClock {
                text: root.timeText
                size: Math.round(108 * root.uiScale)
                weight: 560
            }

            GlassText {
                visible: root.ampmText !== ""
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.round(18 * root.uiScale)
                text: root.ampmText
                size: Math.round(22 * root.uiScale)
                strong: true
                soft: true
            }
        }

        GlassText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: OneLook.day(clock.date)
            size: Math.round(20 * root.uiScale)
            soft: true
        }
    }

    // ===== Password pill =====
    Item {
        id: authBox
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(root.height * 0.60)
        width: Math.round(336 * root.uiScale)
        height: Math.round(58 * root.uiScale)

        property real shakeX: 0
        transform: Translate { x: authBox.shakeX }

        SequentialAnimation {
            id: shake
            NumberAnimation { target: authBox; property: "shakeX"; to: -10; duration: 45 }
            NumberAnimation { target: authBox; property: "shakeX"; to: 10; duration: 60 }
            NumberAnimation { target: authBox; property: "shakeX"; to: -6; duration: 55 }
            NumberAnimation { target: authBox; property: "shakeX"; to: 6; duration: 50 }
            NumberAnimation { target: authBox; property: "shakeX"; to: 0; duration: 45 }
        }

        GlassPane {
            anchors.fill: parent
            deep: true
            continuous: false
            radius: height / 2
            tint: root.failed ? Qt.alpha(Glass.red, 0.22) : Glass.tintDeep
        }

        GlassIcon {
            id: leadIcon
            x: Math.round(18 * root.uiScale)
            anchors.verticalCenter: parent.verticalCenter
            size: Math.round(22 * root.uiScale)
            name: root.context.unlockInProgress ? "hourglass_top" : (root.failed ? "error" : "lock")
            color: root.failed ? Glass.warnInk : Glass.inkSoft
        }

        GlassText {
            anchors {
                left: leadIcon.right
                leftMargin: Math.round(12 * root.uiScale)
                right: actKey.left
                rightMargin: Math.round(8 * root.uiScale)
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
                leftMargin: Math.round(12 * root.uiScale)
                verticalCenter: parent.verticalCenter
            }
            visible: root.dotCount > 0
            spacing: Math.round(7 * root.uiScale)

            Repeater {
                model: root.dotCount
                Rectangle {
                    width: Math.round(9 * root.uiScale)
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
                rightMargin: Math.round(7 * root.uiScale)
                verticalCenter: parent.verticalCenter
            }
            width: Math.round(44 * root.uiScale)
            height: width
            radius: width / 2
            color: root.context.ctrlHeld ? Glass.amber : (root.dotCount > 0 ? Glass.active : Glass.fill)
            Behavior on color { ColorAnimation { duration: 120 } }

            GlassIcon {
                anchors.centerIn: parent
                size: Math.round(20 * root.uiScale)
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
        y: authBox.y + authBox.height + Math.round(14 * root.uiScale)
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
            leftMargin: Math.round(28 * root.uiScale)
            bottom: parent.bottom
            bottomMargin: Math.round(24 * root.uiScale)
        }
        spacing: Math.round(10 * root.uiScale)

        Rectangle {
            visible: battery.available
            height: Math.round(36 * root.uiScale)
            width: batRow.implicitWidth + Math.round(24 * root.uiScale)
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
            height: Math.round(36 * root.uiScale)
            width: Math.min(Math.round(340 * root.uiScale), mediaRow.implicitWidth + Math.round(24 * root.uiScale))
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
                    width: Math.min(implicitWidth, Math.round(280 * root.uiScale))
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
            rightMargin: Math.round(28 * root.uiScale)
            bottom: parent.bottom
            bottomMargin: Math.round(24 * root.uiScale)
        }
        spacing: Math.round(8 * root.uiScale)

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
