import QtQuick
import Quickshell

// Text on glass. Native rendering up to title size: at one pixel per pixel it is clearly sharper than Qt's own.
// A window that draws its content scaled (`scaledText`, the OnePlus phone) gets Qt's own: native glyphs resampled at a
// fractional scale break up into stray pixels at their edges.
Text {
    property int size: Glass.textSize
    property bool strong: false
    property bool soft: false
    property bool digits: false          // every digit equally wide

    color: soft ? Glass.inkSoft : Glass.ink
    textFormat: Text.PlainText
    elide: Text.ElideRight
    renderType: size <= 24 && !(QsWindow.window && QsWindow.window.scaledText === true) ? Text.NativeRendering : Text.QtRendering
    font.family: Glass.font
    font.pixelSize: size
    font.weight: strong ? Font.DemiBold : Font.Medium
    font.letterSpacing: size >= 19 ? -0.012 * size : 0
    font.features: digits ? { "tnum": 1 } : ({})
}
