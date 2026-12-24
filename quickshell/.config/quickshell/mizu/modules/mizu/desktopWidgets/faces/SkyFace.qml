import QtQuick
import QtQuick.Shapes
import qs.modules.common.glass
import "SkyMath.js" as S

// The sun on its arc between today's sunrise and sunset. At night the arc rests and the card tells when the sun is back.
Item {
    id: root
    required property date now
    property string rise: ""
    property string set: ""
    property bool asking: false
    readonly property int riseAt: S.minutes(root.rise)
    readonly property int setAt: S.minutes(root.set)
    readonly property var sun: S.sun(root.now.getHours() * 60 + root.now.getMinutes(), root.riseAt, root.setAt)
    readonly property var curve: [32, 126, width / 2, -14, width - 32, 126]
    readonly property var here: S.upTo(root.curve, root.sun ? root.sun.share : 0)

    function hhmm(at) { return at < 0 ? "–" : String(Math.floor(at / 60)).padStart(2, "0") + ":" + String(at % 60).padStart(2, "0") }

    GlassText {
        x: 24; y: 18; width: 200; strong: true; digits: true
        text: !root.sun ? (root.asking ? Glass.t("Asking for the sun", "Đang hỏi giờ mặt trời") : Glass.t("No sun times yet", "Chưa có giờ mặt trời"))
            : root.sun.next === "set" ? Glass.t("Sunset ", "Mặt trời lặn ") + root.hhmm(root.setAt) : Glass.t("Sunrise ", "Mặt trời mọc ") + root.hhmm(root.riseAt)
    }
    GlassText {
        anchors { right: parent.right; rightMargin: 24 }
        y: 20; width: 140; horizontalAlignment: Text.AlignRight
        size: Glass.textSmall; soft: true; digits: true
        text: root.sun ? Glass.t("in ", "còn ") + S.span(root.sun.left, Glass.t("en", "vi") === "vi") : ""
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Glass.track; strokeWidth: 3; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            startX: root.curve[0]; startY: root.curve[1]
            PathQuad { controlX: root.curve[2]; controlY: root.curve[3]; x: root.curve[4]; y: root.curve[5] }
        }
        ShapePath {
            strokeColor: root.sun && root.sun.up ? Glass.sun : "transparent"; strokeWidth: 3; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            startX: root.curve[0]; startY: root.curve[1]
            PathQuad { controlX: root.here.cx; controlY: root.here.cy; x: root.here.x; y: root.here.y }
        }
    }
    Rectangle { visible: root.sun !== null && root.sun.up; x: Math.round(root.here.x - 10); y: Math.round(root.here.y - 10); width: 20; height: 20; radius: 10; color: Glass.sun }
    GlassIcon { visible: root.sun !== null && !root.sun.up; anchors.horizontalCenter: parent.horizontalCenter; y: 84; name: "bedtime"; size: 34; color: Glass.inkSoft }

    GlassText { x: 24; y: 140; text: root.hhmm(root.riseAt); size: Glass.textSmall; soft: true; digits: true }
    GlassText { anchors { right: parent.right; rightMargin: 24 } y: 140; text: root.hhmm(root.setAt); size: Glass.textSmall; soft: true; digits: true }
}
