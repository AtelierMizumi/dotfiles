pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common
import "ToggleParse.js" as P

// Do Not Disturb that ends by itself: in an hour, or at 7 in the morning. Remembered, so a restart of the shell cannot
// leave it on for good. Switching Do Not Disturb by hand ends it.
Singleton {
    id: root

    readonly property bool available: true
    readonly property bool busy: false
    readonly property string error: ""
    property double until: 0               // ms; 0: no timer
    readonly property string clock: until > 0 ? Qt.formatTime(new Date(until), "HH:mm") : ""
    readonly property bool quiet: !SettingsService.flag("notify.on")
    property bool restored: false

    function when(choice) { return Qt.formatTime(new Date(P.quietUntil(choice, Date.now())), "H:mm") }
    function refresh() { tick() }
    function start(choice) {
        const end = P.quietUntil(choice, Date.now())
        if (end === 0)
            return
        until = end
        choose = choice
        save()
        SettingsService.set("notify.on", false)
    }
    function cancel() {
        until = 0
        save()
        SettingsService.set("notify.on", true)
    }
    property string choose: ""

    function save() { Quickshell.execDetached(["sh", Directories.script("state/phone-state.sh"), "save", "quiet", String(until)]) }
    function tick() {
        if (until > 0 && restored && SettingsService.loaded && Date.now() >= until)
            cancel()
    }
    onQuietChanged: if (!quiet && until > 0 && SettingsService.loaded) { until = 0; save() }
    onUntilChanged: if (until === 0) choose = ""

    // By the clock on the wall: one long timer would stand still while the laptop sleeps.
    Timer { interval: 15000; repeat: true; running: root.until > 0; triggeredOnStart: true; onTriggered: root.tick() }

    Process {
        running: true
        command: ["sh", Directories.script("state/phone-state.sh"), "load", "quiet"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.until === 0)
                    root.until = Number(text.trim()) || 0
                root.restored = true
            }
        }
    }
}
