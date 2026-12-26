pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.common

// The phones there are to choose from (Settings > Quick > Phone model): the shell's own in assets/phones, and those
// added with scripts/phone/add-phone.sh in ~/.local/share/mizu/phones. `body` is the chosen one, read while `wanted`.
Singleton {
    id: root

    readonly property string standard: "oneplus-13"
    property bool wanted: false
    property var list: []              // [{ id, name, folder }]
    property var body: null            // its phone.json
    property string error: ""
    readonly property var chosen: list.find(p => p.id === SettingsService.get("phone.model")) ?? list.find(p => p.id === standard) ?? null
    readonly property string folder: chosen ? chosen.folder : ""

    readonly property var finishes: body && body.finishes ? body.finishes : []
    readonly property color finish: {
        const f = finishes.find(e => e.name === SettingsService.get("phone.finish")) ?? finishes[0]
        return f ? f.color : Qt.color("white")
    }

    function refresh() { scan.running = true }

    Process {
        id: scan
        running: true
        // Only the start of each file is read: its name stands there.
        command: ["sh", "-c", 'for f in "$1"/*/phone.json "$2"/*/phone.json; do [ -f "$f" ] && printf "%s\\t%s\\n" "${f%/phone.json}" "$(head -c 200 "$f" | tr -d "\\n\\t")"; done; true', "sh",
            Directories.asset("phones"), (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/mizu/phones"]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = []
                for (const line of text.split("\n")) {
                    const cut = line.indexOf("\t")
                    const name = /"format":[12],"name":"((?:[^"\\]|\\.)*)"/.exec(line)
                    if (cut < 0 || !name)
                        continue
                    const folder = line.slice(0, cut), id = folder.split("/").pop()
                    if (!found.some(p => p.id === id))
                        found.push({ id: id, folder: folder, name: JSON.parse('"' + name[1] + '"') })
                }
                root.list = found
            }
        }
    }

    onFolderChanged: body = null

    FileView {
        path: root.folder !== "" && (root.wanted || root.body !== null) ? root.folder + "/phone.json" : ""
        onLoaded: {
            try {
                const b = JSON.parse(text())
                if ((b.format !== 1 && b.format !== 2) || !Array.isArray(b.parts) || !Array.isArray(b.looks) || !Array.isArray(b.display))
                    throw new Error("not a phone")
                root.body = b
                root.error = ""
            } catch (e) {
                root.error = root.folder + ": " + e
                console.warn("OnePhones:", root.error)
                if (root.chosen && root.chosen.id !== root.standard)
                    SettingsService.set("phone.model", root.standard)
            }
        }
    }
}
