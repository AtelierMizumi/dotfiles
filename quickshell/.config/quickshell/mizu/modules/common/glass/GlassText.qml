import QtQuick

// Text on glass. Native rendering up to title size: at one pixel per pixel it is clearly sharper than Qt's own.
Text {
    property int size: Glass.textSize
    property bool strong: false
    property bool soft: false
    property bool digits: false          // every digit equally wide

    color: soft ? Glass.inkSoft : Glass.ink
    textFormat: Text.PlainText
    elide: Text.ElideRight
    renderType: size <= 24 ? Text.NativeRendering : Text.QtRendering
    font.family: Glass.font
    font.pixelSize: size
    font.weight: strong ? Font.DemiBold : Font.Medium
    font.letterSpacing: size >= 19 ? -0.012 * size : 0
    font.features: digits ? { "tnum": 1 } : ({})
}
