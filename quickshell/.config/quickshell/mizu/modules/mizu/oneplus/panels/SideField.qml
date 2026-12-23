import QtQuick
import qs.modules.common.glass
import qs.modules.mizu.oneplus

// Single-line glass input (password when `secret` is true, with an eye key to reveal).
Rectangle {
    id: root

    property string placeholder: ""
    property alias text: input.text
    property bool secret: false
    property bool revealed: false
    signal accepted()

    function focusInput() { input.forceActiveFocus() }

    width: 316
    height: 44
    radius: 14
    color: Glass.tileOff

    TextInput {
        id: input
        x: 14
        y: 0
        width: root.width - (root.secret ? 52 : 28)
        height: root.height
        verticalAlignment: TextInput.AlignVCenter
        color: Glass.ink
        selectionColor: Glass.blue
        selectedTextColor: Glass.ink
        font.family: Glass.font
        font.pixelSize: Glass.textSize
        echoMode: root.secret && !root.revealed ? TextInput.Password : TextInput.Normal
        clip: true
        onAccepted: root.accepted()
    }
    GlassText {
        x: 14
        y: 0
        width: input.width
        height: root.height
        verticalAlignment: Text.AlignVCenter
        visible: input.text === ""
        text: root.placeholder
        soft: true
    }
    OneKey {
        visible: root.secret
        x: root.width - 42
        y: 4
        width: 36
        height: 36
        size: 18
        bare: true
        icon: root.revealed ? "visibility_off" : "visibility"
        name: root.revealed ? OneLook.t("Hide password", "Ẩn mật khẩu") : OneLook.t("Show password", "Hiện mật khẩu")
        onTapped: root.revealed = !root.revealed
    }
}
