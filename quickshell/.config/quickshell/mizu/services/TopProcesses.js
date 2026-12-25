// Which programs keep the processor busy (TopProcesses.qml). Two looks at /proc, taken a moment apart.

// The desktop itself, and what it cannot do without. The kernel cuts names at 15 characters.
const KEEP = ["qs", "quickshell", "niri", "systemd", "dbus-broker", "dbus-broker-lau", "dbus-daemon", "pipewire", "pipewire-pulse", "wireplumber",
              "Xwayland", "xwayland-satell", "fcitx5", "sddm", "sddm-helper", "kwin_wayland", "polkit-kde-auth", "xdg-desktop-por", "kwalletd6"]

// Text of scripts/system/top-processes.sh: "own <pids>", "ticks <per second>", optional "cores", "pagesize", "cputemp",
// then /proc/<pid>/stat lines.
function parse(text) {
    const look = { ticks: 100, cores: 1, pageSize: 4096, cpuTempC: null, processes: {} }
    let own = {}
    for (const line of String(text || "").split("\n")) {
        if (line.startsWith("own ")) {
            own = {}
            for (const pid of line.slice(4).split(" "))
                own[pid] = true
        } else if (line.startsWith("ticks ")) {
            look.ticks = Number(line.slice(6)) || 100
        } else if (line.startsWith("cores ")) {
            const c = Number(line.slice(6))
            look.cores = c > 0 ? Math.round(c) : 1
        } else if (line.startsWith("pagesize ")) {
            const ps = Number(line.slice(9))
            look.pageSize = ps > 0 ? ps : 4096
        } else if (line.startsWith("cputemp ")) {
            const raw = Number(line.slice(8))
            look.cpuTempC = isFinite(raw) && raw > 0 ? Math.round(raw > 1000 ? raw / 1000 : raw) : null
        } else {
            // A name may hold spaces and brackets: it ends at the last one.
            const open = line.indexOf("("), close = line.lastIndexOf(")")
            if (open < 1 || close < open)
                continue
            const rest = line.slice(close + 2).split(" ")
            if (rest.length < 20)
                continue
            const pid = line.slice(0, open - 1)
            const ppid = Number(rest[1])
            // Skip kernel threads (kthreadd and its children such as kworker/*).
            if (pid === "2" || ppid === 2)
                continue
            const rssPages = Number(rest[21]) || 0
            look.processes[pid] = {
                name: line.slice(open + 1, close),
                cpu: Number(rest[11]) + Number(rest[12]),
                start: rest[19],
                rssBytes: Math.max(0, rssPages) * look.pageSize,
                mine: own[pid] === true
            }
        }
    }
    return look
}

// Busiest programs, grouped by owner and name. `sortBy` is "cpu" (default, normalized to total machine cores) or "mem" (RSS).
function rank(before, after, seconds, limit, sortBy) {
    const mode = sortBy === "mem" ? "mem" : "cpu"
    if (!after)
        return []
    if (mode !== "mem" && (!before || !(seconds > 0)))
        return []
    const cores = Math.max(1, after.cores || 1)
    const programs = {}
    for (const pid of Object.keys(after.processes)) {
        const now = after.processes[pid], old = before ? before.processes[pid] : null
        // The same number with another start time is another process.
        const spent = old && old.start === now.start ? now.cpu - old.cpu : now.cpu
        const key = (now.mine ? "m " : "o ") + now.name
        const p = programs[key] = programs[key] || { name: now.name, percent: 0, rssBytes: 0, mine: now.mine, processes: [] }
        if (before && seconds > 0)
            p.percent += Math.max(0, spent) / after.ticks / seconds * 100 / cores
        p.rssBytes += now.rssBytes || 0
        p.processes.push({ pid: Number(pid), start: now.start })
    }
    const list = Object.keys(programs).map(k => programs[k])
    if (mode === "mem") {
        return list.filter(p => p.rssBytes >= 1048576)
            .sort((a, b) => b.rssBytes - a.rssBytes).slice(0, limit)
            .map(p => Object.assign(p, { percent: Math.round(p.percent) }))
    }
    return list.filter(p => p.percent >= 0.5)
        .sort((a, b) => b.percent - a.percent).slice(0, limit)
        .map(p => Object.assign(p, { percent: Math.round(p.percent) }))
}

// What the kernel calls a browser's helper says little to a person.
const NAMES = { "Isolated Web Co": "Web page (browser)", "Web Content": "Web page (browser)", "WebExtensions": "Browser extensions", "Privileged Cont": "Browser", "zen-bin": "Zen" }
const NAMES_VI = { "Isolated Web Co": "Trang web (trình duyệt)", "Web Content": "Trang web (trình duyệt)", "WebExtensions": "Tiện ích trình duyệt", "Privileged Cont": "Trình duyệt", "zen-bin": "Zen" }
function label(name, vietnamese) { return (vietnamese ? NAMES_VI : NAMES)[name] || name }

const ICONS = {
    "zen-bin": "zen-browser",
    "Isolated Web Co": "zen-browser",
    "Web Content": "zen-browser",
    "WebExtensions": "zen-browser",
    "Privileged Cont": "zen-browser",
    "discord-phoenix": "discord",
    "Discord": "discord",
    "steamwebhelper": "steam",
    "steam": "steam",
    "firefox": "firefox",
    "chromium": "chromium",
    "ghostty": "com.mitchellh.ghostty"
}
function iconName(name) { return ICONS[name] || name }

function closable(program) { return !!program && program.mine === true && KEEP.indexOf(program.name) < 0 }

if (typeof module !== "undefined") module.exports = { parse, rank, closable, label, iconName }
