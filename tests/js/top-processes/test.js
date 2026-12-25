// The busiest programs, from two looks at /proc, and which of them may be closed from the bar.
const assert = require("assert")
const T = require(require("../lib/locate.js")("services/TopProcesses.js"))
// pid (name) state ... utime(14) stime(15) ... starttime(22)
const stat = (pid, name, cpu, start) => `${pid} (${name}) S 1 1 1 0 -1 4194560 1 0 0 0 ${cpu} 0 0 0 20 0 1 0 ${start} 1 1`
const look = (own, ...lines) => T.parse("own " + own.join(" ") + "\nticks 100\n" + lines.join("\n") + "\n")

const a = look([10, 11, 20, 40], stat(10, "steamwebhelper", 1000, 5), stat(11, "steamwebhelper", 500, 6), stat(20, "Web Content (x)", 100, 7),
               stat(30, "droid.app", 50, 8), stat(40, "gone", 900, 9), stat(50, "reused", 9000, 10))
const b = look([10, 11, 20, 60], stat(10, "steamwebhelper", 1150, 5), stat(11, "steamwebhelper", 530, 6), stat(20, "Web Content (x)", 140, 7),
               stat(30, "droid.app", 170, 8), stat(50, "other", 100, 99), stat(60, "newborn", 30, 100))
const r = T.rank(a, b, 2, 5)
assert.deepStrictEqual(r.map(p => [p.name, p.percent]), [["steamwebhelper", 90], ["droid.app", 60], ["other", 50], ["Web Content (x)", 20], ["newborn", 15]])
// All its processes go together, each with its start time.
assert.deepStrictEqual(r[0].processes, [{ pid: 10, start: "5" }, { pid: 11, start: "6" }])
// Only the user's own can be closed.
assert.strictEqual(r[0].mine, true)
assert.strictEqual(r[1].mine, false)
assert.strictEqual(T.rank(a, b, 2, 2).length, 2)
assert.deepStrictEqual(T.rank(null, b, 2, 5), [])
assert.deepStrictEqual(T.rank(a, b, 0, 5), [])
assert.deepStrictEqual(T.parse("").processes, {})

// What the desktop stands on has no close button, whoever owns it.
for (const name of ["qs", "quickshell", "niri", "systemd", "dbus-broker", "pipewire", "wireplumber", "Xwayland", "xwayland-satell", "fcitx5", "sddm-helper", "kwin_wayland"])
    assert.strictEqual(T.closable({ name, mine: true }), false, name)
assert.strictEqual(T.closable({ name: "steamwebhelper", mine: true }), true)
assert.strictEqual(T.closable({ name: "steamwebhelper", mine: false }), false)
assert.strictEqual(T.label("Isolated Web Co", true), "Trang web (trình duyệt)")
assert.strictEqual(T.label("ghostty", true), "ghostty")

// Kernel threads (pid 2 or ppid 2) never show up in the user's busiest list.
const statFull = (pid, name, ppid, cpu, start, rss) =>
    `${pid} (${name}) S ${ppid} 1 1 0 -1 4194560 1 0 0 0 ${cpu} 0 0 0 20 0 1 0 ${start} 1 ${rss}`
const kBefore = T.parse(
    "own 100 101 102\nticks 100\ncores 4\npagesize 4096\ncputemp 61000\n" +
    statFull(2, "kthreadd", 0, 500, 1, 0) + "\n" +
    statFull(15, "kworker/u65:13+events_unbound", 2, 5000, 2, 0) + "\n" +
    statFull(100, "zen-bin", 1, 1000, 10, 262144) + "\n" +
    statFull(101, "discord-phoenix", 1, 100, 11, 131072) + "\n" +
    statFull(102, "tiny", 1, 10, 12, 100) + "\n"
)
const kAfter = T.parse(
    "own 100 101 102\nticks 100\ncores 4\npagesize 4096\ncputemp 61000\n" +
    statFull(2, "kthreadd", 0, 900, 1, 0) + "\n" +
    statFull(15, "kworker/u65:13+events_unbound", 2, 9000, 2, 0) + "\n" +
    statFull(100, "zen-bin", 1, 1400, 10, 393216) + "\n" +
    statFull(101, "discord-phoenix", 1, 100, 11, 524288) + "\n" +
    statFull(102, "tiny", 1, 10, 12, 100) + "\n"
)
assert.strictEqual(kAfter.processes["2"], undefined)
assert.strictEqual(kAfter.processes["15"], undefined)
assert.strictEqual(kAfter.cores, 4)
assert.strictEqual(kAfter.cpuTempC, 61)
assert.strictEqual(T.parse("").cpuTempC, null)

// Total-system CPU normalization: 400 ticks over 2s on 4 cores = 200% of one core = 50% of machine.
const cpuRanked = T.rank(kBefore, kAfter, 2, 5, "cpu")
assert.deepStrictEqual(cpuRanked.map(p => [p.name, p.percent]), [["zen-bin", 50]])

// RAM RSS ranking works even without a prior sample, sums grouped processes, and drops < 1 MB.
const memBefore = null
const memAfter = T.parse(
    "own 100 101 102 103\nticks 100\ncores 4\npagesize 4096\n" +
    statFull(100, "zen-bin", 1, 0, 10, 262144) + "\n" +   // 1024 MB
    statFull(103, "zen-bin", 1, 0, 13, 262144) + "\n" +   // +1024 MB = 2048 MB
    statFull(101, "discord-phoenix", 1, 0, 11, 131072) + "\n" + // 512 MB
    statFull(102, "tiny", 1, 0, 12, 100) + "\n"           // 0.4 MB (< 1 MB)
)
const memRanked = T.rank(memBefore, memAfter, 1, 5, "mem")
assert.deepStrictEqual(memRanked.map(p => [p.name, p.rssBytes]), [
    ["zen-bin", 2048 * 1024 * 1024],
    ["discord-phoenix", 512 * 1024 * 1024]
])

// App icon mapping
assert.strictEqual(T.iconName("zen-bin"), "zen-browser")
assert.strictEqual(T.iconName("Isolated Web Co"), "zen-browser")
assert.strictEqual(T.iconName("discord-phoenix"), "discord")
assert.strictEqual(T.iconName("steamwebhelper"), "steam")
assert.strictEqual(T.iconName("unknown-app"), "unknown-app")

console.log("top processes passed")
