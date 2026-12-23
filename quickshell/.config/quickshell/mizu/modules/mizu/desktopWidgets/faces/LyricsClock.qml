import QtQuick
import qs.services
import "../../../common/functions/LyricsMath.js" as LM
import "LyricsRows.js" as R

// The song that plays, its lines, and the moment it is at. Nothing here runs with the screen's frames: the player is asked
// four times a second, a clock (LyricsMath.observe) runs on between, and one timer waits for the next line. `beat()` says
// that whoever follows single words should look at `time()` again: a new line, a pause, a jump.
Item {
    id: root
    property bool wanted: true
    visible: false

    MediaSource { id: media }
    readonly property var player: media.player
    readonly property bool present: root.player !== null && root.player !== undefined
    readonly property bool playing: media.playing
    readonly property string title: root.player ? String(root.player.trackTitle ?? "") : ""
    readonly property string artist: root.player ? String(root.player.trackArtist ?? "") : ""
    readonly property string album: root.player ? String(root.player.trackAlbum ?? "") : ""
    readonly property real length: root.player && root.player.lengthSupported ? Number(root.player.length) : 0
    readonly property string url: {
        const u = root.player && root.player.metadata ? root.player.metadata["xesam:url"] : ""
        return typeof u === "string" ? u : ""
    }
    readonly property var lines: LyricsService.lines
    readonly property real rate: LM.songRate(root.lines)
    property int index: -1
    property bool gap: false
    signal beat()

    // ===== which song =====
    readonly property string song: [root.title, root.artist, root.url].join("\u241f")
    readonly property string request: [root.song, root.album, Math.round(root.length)].join("\u241f")
    onSongChanged: { state_.clock = LM.clockReset(0, Date.now()); state_.last = -1; state_.stale = 0; root.poll(); root.look() }
    onRequestChanged: ask.restart()
    onWantedChanged: ask.restart()
    // Players change the title first and the length a moment later.
    Timer {
        id: ask
        interval: 500
        onTriggered: {
            if (!root.wanted) return
            if (root.title === "") LyricsService.clear()
            else LyricsService.request(root.artist, root.title, root.album, root.length, root.url)
        }
    }

    // ===== the clock =====
    QtObject { id: state_; property var clock: LM.clockReset(0, 0); property real last: -1; property int stale: 0 }
    // The sound leaves the speakers a moment after the player says so, and a reading is never newer than the truth.
    function time() { return LM.estimate(state_.clock, Date.now(), root.playing) + 0.2 + LyricsService.syncTotal / 1000 }
    function poll() {
        const p = root.player
        if (!p || !p.positionSupported)
            return
        p.positionChanged()
        const read = Number(p.position)
        if (!isFinite(read))
            return
        const trust = LM.pollTrust(state_.last, read, state_.stale, root.playing)
        state_.last = read
        state_.stale = trust.stale
        if (!trust.use)
            return
        const now = Date.now(), before = LM.estimate(state_.clock, now, root.playing)
        state_.clock = LM.observe(state_.clock, read, now, root.playing)
        if (Math.abs(LM.estimate(state_.clock, now, root.playing) - before) > 0.08)
            root.look()
    }
    onPlayingChanged: {
        const now = Date.now()
        state_.clock = LM.clockReset(LM.estimate(state_.clock, now, !root.playing), now)
        state_.last = -1
        state_.stale = 0
        root.poll()
        root.look()
    }
    Timer { interval: 250; repeat: true; running: root.wanted && root.present && (root.playing || state_.last < 0); onTriggered: root.poll() }

    // ===== the next line =====
    function look() {
        const t = root.time()
        root.index = R.at(root.lines, t)
        root.gap = R.gap(root.lines, t)
        next.stop()
        const wait = R.wait(root.lines, t)
        if (wait >= 0 && root.playing && root.wanted) {
            next.interval = Math.min(60000, Math.max(8, Math.ceil(wait * 1000) + 2))
            next.start()
        }
        root.beat()
    }
    onLinesChanged: root.look()
    Timer { id: next; onTriggered: root.look() }
    Connections { target: LyricsService; function onSyncTotalChanged() { root.look() } function onWordsOnChanged() { root.look() } }

    // When the words of line `i` are sung.
    function spans(i, tokens) {
        const line = root.lines[i], after = root.lines[i + 1]
        const room = after ? after.t - line.t : Infinity
        const known = line.end !== undefined && line.end > line.t ? line.end - line.t : undefined
        return LM.spansFor(tokens, line.t, LM.sungSpan(line.text, room, root.rate, known), line.marks)
    }
}
