import QtQuick

Text {
    property real size: 15
    property bool strong: false

    color: OneLook.ink
    textFormat: Text.PlainText
    elide: Text.ElideRight
    font.family: OneLook.sans
    font.pixelSize: size
    font.weight: strong ? Font.DemiBold : Font.Normal
}
