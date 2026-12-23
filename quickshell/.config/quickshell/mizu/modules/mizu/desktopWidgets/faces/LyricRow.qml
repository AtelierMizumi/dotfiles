import QtQuick
import qs.services
import qs.modules.common.glass
import "../../../common/functions/LyricsMath.js" as LM
import "LyricsRows.js" as R

// One line of a song. It lights as a whole, or, when the file says when each word is sung, word by word from left to right.
Item {
    id: root
    required property var clock
    required property int place               // its number in the song
    readonly property var line: root.clock.lines[root.place] ?? { t: 0, text: "" }
    readonly property bool on: root.clock.index === root.place
    readonly property bool sungBefore: root.place < root.clock.index
    readonly property bool byWord: LyricsService.wordsOn && R.timed(root.line)
    readonly property var tokens: root.byWord ? LM.tokens(root.line.text) : [{ s: root.line.text, gap: false }]
    readonly property var spans: root.byWord ? root.clock.spans(root.place, root.tokens) : []
    readonly property real fit: R.fit(words.implicitWidth, root.width)
    readonly property bool tooLong: words.implicitWidth * root.fit > root.width + 0.5

    function follow() {
        const t = root.clock.time(), going = root.clock.playing
        for (let i = 0; i < parts.count; i++) {
            const part = parts.itemAt(i)
            if (part)
                part.sing(root.byWord && root.on ? R.sung(root.spans[i], t) : { part: root.on || (root.byWord && root.sungBefore) ? 1 : 0, start: 0, rest: 0 }, going)
        }
    }
    onOnChanged: root.follow()
    Component.onCompleted: root.follow()
    Connections { target: root.clock; enabled: root.on; function onBeat() { root.follow() } }

    layer.enabled: root.tooLong
    layer.effect: ShaderEffect {
        readonly property real fadeFrom: 0.93
        fragmentShader: Qt.resolvedUrl("../../../common/glass/fade.frag.qsb")
    }

    Row {
        id: words
        anchors.verticalCenter: parent.verticalCenter
        transformOrigin: Item.Left
        scale: root.fit
        Repeater {
            id: parts
            model: root.tokens
            Item {
                id: word
                required property var modelData
                property real part: 0
                width: dim.implicitWidth + (modelData.gap ? 12 : 0)
                height: dim.implicitHeight
                // `how`: LyricsRows.sung. Sung from here on by one animation, which only runs while the word does.
                function sing(how, going) {
                    run.stop(); later.stop()
                    if (!root.byWord) return
                    word.part = how.part
                    if (!going || how.rest <= 0) return
                    run.duration = Math.max(1, how.rest * 1000)
                    if (how.start > 0) { later.interval = how.start * 1000; later.start() } else run.start()
                }
                NumberAnimation { id: run; target: word; property: "part"; to: 1 }
                Timer { id: later; onTriggered: run.start() }

                component Ink: Text {
                    x: word.modelData.gap ? 12 : 0
                    text: word.modelData.s
                    textFormat: Text.PlainText
                    color: Glass.ink
                    font { family: Glass.font; pixelSize: 42; weight: Font.DemiBold; letterSpacing: -0.8 }
                }
                Ink { id: dim; opacity: root.byWord && root.on ? 0.45 : 1 }
                Item {
                    visible: root.byWord && word.part > 0
                    height: parent.height
                    width: Math.ceil(word.width * word.part)
                    clip: true
                    Ink { }
                }
            }
        }
    }
}
