// Which programs keep the processor busy (TopProcesses.qml). Two looks at /proc, taken a moment apart.

// The desktop itself, and what it cannot do without. The kernel cuts names at 15 characters.
const KEEP = ["qs", "quickshell", "niri", "systemd", "dbus-broker", "dbus-broker-lau", "dbus-daemon", "pipewire", "pipewire-pulse", "wireplumber",
              "Xwayland", "xwayland-satell", "fcitx5", "sddm", "sddm-helper", "kwin_wayland", "polkit-kde-auth", "xdg-desktop-por", "kwalletd6"]

// Text of scripts/system/top-processes.sh: "own <pids>", "ticks <per second>", then /proc/<pid>/stat lines.
function parse(text) {
    const look = { ticks: 100, processes: {} }
    let own = {}
    for (const line of String(text || "").split("\n")) {
        if (line.startsWith("own ")) {
            own = {}
            for (const pid of line.slice(4).split(" "))
                own[pid] = true
        } else if (line.startsWith("ticks ")) {
            look.ticks = Number(line.slice(6)) || 100
        } else {
            // A name may hold spaces and brackets: it ends at the last one.
            const open = line.indexOf("("), close = line.lastIndexOf(")")
            if (open < 1 || close < open)
                continue
            const rest = line.slice(close + 2).split(" ")
            if (rest.length < 20)
                continue
            const pid = line.slice(0, open - 1)
            look.processes[pid] = { name: line.slice(open + 1, close), cpu: Number(rest[11]) + Number(rest[12]), start: rest[19], mine: own[pid] === true }
        }
    }
    return look
}

// Shares of one core over `seconds`, a program's processes added up, the busiest first.
function rank(before, after, seconds, limit) {
    if (!before || !after || !(seconds > 0))
        return []
    const programs = {}
    for (const pid of Object.keys(after.processes)) {
        const now = after.processes[pid], old = before.processes[pid]
        // The same number with another start time is another process.
        const spent = old && old.start === now.start ? now.cpu - old.cpu : now.cpu
        const key = (now.mine ? "m " : "o ") + now.name
        const p = programs[key] = programs[key] || { name: now.name, percent: 0, mine: now.mine, processes: [] }
        p.percent += Math.max(0, spent) / after.ticks / seconds * 100
        p.processes.push({ pid: Number(pid), start: now.start })
    }
    return Object.keys(programs).map(k => programs[k]).filter(p => p.percent >= 0.5)
        .sort((a, b) => b.percent - a.percent).slice(0, limit).map(p => Object.assign(p, { percent: Math.round(p.percent) }))
}

// What the kernel calls a browser's helper says little to a person.
const NAMES = { "Isolated Web Co": "Web page (browser)", "Web Content": "Web page (browser)", "WebExtensions": "Browser extensions", "Privileged Cont": "Browser", "zen-bin": "Zen" }
const NAMES_VI = { "Isolated Web Co": "Trang web (trình duyệt)", "Web Content": "Trang web (trình duyệt)", "WebExtensions": "Tiện ích trình duyệt", "Privileged Cont": "Trình duyệt", "zen-bin": "Zen" }
function label(name, vietnamese) { return (vietnamese ? NAMES_VI : NAMES)[name] || name }

function closable(program) { return !!program && program.mine === true && KEEP.indexOf(program.name) < 0 }

if (typeof module !== "undefined") module.exports = { parse, rank, closable, label }
