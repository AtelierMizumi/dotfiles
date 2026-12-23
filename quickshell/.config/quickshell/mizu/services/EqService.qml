pragma Singleton
import QtQuick
import Quickshell
import "ToggleParse.js" as P

// Where the sound goes: every output with its EQ presets (PipeWire sinks, pipewire/ in this repository). `next` steps
// through the presets of the device in use and never jumps to another device.
Singleton {
    id: root

    property alias watched: tool.watched
    property alias near: tool.near
    readonly property bool available: devices.length > 0
    property alias busy: tool.busy
    property alias error: tool.error

    property var sinks: []
    property string current: ""
    readonly property var devices: P.eq(sinks, current)
    readonly property var device: P.deviceOf(devices, current)
    readonly property var presets: device ? device.presets : []
    readonly property var preset: presets.find(p => p.id === current) ?? null
    readonly property bool onHeadphones: device !== null && device.kind !== "speaker" && device.kind !== "hdmi"

    function refresh() { tool.refresh() }
    function use(id) {
        if (id === current || !sinks.some(s => s.name === id))
            return
        current = id
        tool.run(["pactl", "set-default-sink", id], 5)
    }
    function next() {
        const id = P.nextPreset(devices, current)
        if (id !== "")
            use(id)
        return id !== ""
    }

    ToggleTool {
        id: tool
        ask: "timeout 3 pactl get-default-sink 2>/dev/null; echo ___; timeout 3 pactl -f json list sinks 2>/dev/null"
        onAnswered: text => {
            const [name, list] = tool.parts(text, 2)
            let sinks = []
            try { sinks = JSON.parse(list) } catch (e) { }
            sinks = Array.isArray(sinks) ? sinks.map(s => ({ name: s.name, description: s.description })) : []
            if (JSON.stringify(sinks) !== JSON.stringify(root.sinks))
                root.sinks = sinks
            root.current = name.trim()
        }
    }
}
