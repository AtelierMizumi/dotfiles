import QtQuick
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// ColorOS 17 contextual popover opened by right-click or long-press on any Settings row.
// Hosted inside SettingsFace's top overlay so it always clamps cleanly inside the screen.
Item {
    id: root

    readonly property var mt: Theme.of(QsWindow.window)
    readonly property bool dark: mt.dark

    property bool open: false
    property string title: ""
    property string settingKey: ""
    property string copyValue: ""
    property string pinId: ""
    property string advancedLabel: ""
    property real anchorX: 0
    property real anchorY: 0
    property var customActions: []   // optional [{ label, icon, danger, action }]
    property var onAdvanced: null
    property var onReset: null

    signal copyRequested(string value)
    signal toastRequested(string message)
    signal closed()

    anchors.fill: parent
    visible: open || card.opacity > 0.01
    enabled: open
    z: 200

    readonly property bool canReset: settingKey !== "" ? SettingsService.isModified(settingKey) : (onReset !== null)
    readonly property bool pinned: pinId !== "" && SettingsLook.isPinned(pinId)

    function show(spec, gx, gy) {
        title = spec.title || ""
        settingKey = spec.settingKey || ""
        copyValue = spec.copyValue !== undefined ? String(spec.copyValue) : ""
        pinId = spec.pinId || ""
        advancedLabel = spec.advancedLabel || ""
        customActions = Array.isArray(spec.customActions) ? spec.customActions : []
        onAdvanced = typeof spec.onAdvanced === "function" ? spec.onAdvanced : null
        onReset = typeof spec.onReset === "function" ? spec.onReset : null
        anchorX = gx
        anchorY = gy
        open = true
        forceActiveFocus()
    }

    function hide() {
        if (!open)
            return
        open = false
        closed()
    }

    Keys.onEscapePressed: hide()

    // Dim transparent backdrop that catches outside clicks.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: root.hide()
    }

    readonly property real cardWidth: 256
    readonly property real clampedX: Math.max(88, Math.min(root.width - cardWidth - 20, root.anchorX - cardWidth * 0.35))
    readonly property real clampedY: Math.max(20, Math.min(root.height - card.implicitHeight - 20, root.anchorY + 8))

    Rectangle {
        id: card
        x: root.clampedX
        y: root.clampedY
        width: root.cardWidth
        implicitHeight: menuCol.implicitHeight + 16
        radius: 18
        color: root.dark ? SettingsLook.popoverDark : SettingsLook.white
        border.width: 1
        border.color: SettingsLook.hairline(root.dark)
        antialiasing: true
        opacity: root.open ? 1 : 0
        scale: root.open ? 1 : 0.94

        Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

        // Swallow clicks inside the menu itself.
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }

        component MenuRow: Rectangle {
            id: row
            property string icon: ""
            property string label: ""
            property bool danger: false
            property bool enabledAction: true
            signal triggered()

            width: card.width - 12
            height: 40
            radius: 11
            color: rowArea.containsMouse && row.enabledAction ? SettingsLook.pill(root.dark) : "transparent"
            opacity: row.enabledAction ? 1 : 0.42

            Row {
                anchors { left: parent.left; leftMargin: 12; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                spacing: 10

                MaterialIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: row.icon
                    size: 19
                    color: row.danger ? SettingsLook.danger : SettingsLook.ink(root.dark)
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 30
                    elide: Text.ElideRight
                    text: row.label
                    color: row.danger ? SettingsLook.danger : SettingsLook.ink(root.dark)
                    font.family: SettingsLook.font
                    font.pixelSize: 14
                    font.weight: Font.Medium
                }
            }

            MouseArea {
                id: rowArea
                anchors.fill: parent
                hoverEnabled: true
                enabled: row.enabledAction
                cursorShape: row.enabledAction ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: {
                    root.hide()
                    row.triggered()
                }
            }
        }

        Column {
            id: menuCol
            x: 6
            y: 8
            width: parent.width - 12
            spacing: 2

            Text {
                visible: root.title !== ""
                leftPadding: 12
                rightPadding: 12
                topPadding: 4
                bottomPadding: 6
                width: parent.width
                elide: Text.ElideRight
                text: root.title
                color: SettingsLook.inkSub(root.dark)
                font.family: SettingsLook.font
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }

            Rectangle {
                visible: root.title !== ""
                width: parent.width - 16
                x: 8
                height: 1
                color: SettingsLook.divider(root.dark)
            }

            MenuRow {
                visible: root.settingKey !== "" || root.onReset !== null
                icon: "restart_alt"
                label: SettingsLook.t("Reset to default", "Đặt lại mặc định")
                enabledAction: root.canReset
                onTriggered: {
                    if (root.onReset) {
                        root.onReset()
                    } else if (root.settingKey !== "") {
                        SettingsService.resetKey(root.settingKey)
                    }
                    root.toastRequested(SettingsLook.t("Reset to default", "Đã đặt lại mặc định"))
                }
            }

            MenuRow {
                visible: root.copyValue !== ""
                icon: "content_copy"
                label: SettingsLook.t("Copy value", "Sao chép giá trị")
                onTriggered: {
                    root.copyRequested(root.copyValue)
                    root.toastRequested(SettingsLook.t("Copied: ", "Đã chép: ") + root.copyValue)
                }
            }

            MenuRow {
                visible: SettingsLook.canPin(root.pinId)
                icon: root.pinned ? "keep_off" : "push_pin"
                label: root.pinned
                    ? SettingsLook.t("Unpin from Control Centre", "Bỏ ghim khỏi Trung tâm điều khiển")
                    : SettingsLook.t("Pin to Control Centre", "Ghim vào Trung tâm điều khiển")
                onTriggered: {
                    const nowPinned = SettingsLook.togglePin(root.pinId)
                    root.toastRequested(nowPinned
                        ? SettingsLook.t("Pinned to Control Centre", "Đã ghim vào Trung tâm điều khiển")
                        : SettingsLook.t("Unpinned from Control Centre", "Đã bỏ ghim"))
                }
            }

            MenuRow {
                visible: root.advancedLabel !== "" && root.onAdvanced !== null
                icon: "tune"
                label: root.advancedLabel
                onTriggered: {
                    if (root.onAdvanced)
                        root.onAdvanced()
                }
            }

            Repeater {
                model: root.customActions

                delegate: MenuRow {
                    required property var modelData
                    icon: modelData.icon || "bolt"
                    label: modelData.label || ""
                    danger: modelData.danger === true
                    onTriggered: {
                        if (typeof modelData.action === "function")
                            modelData.action()
                    }
                }
            }
        }
    }
}
