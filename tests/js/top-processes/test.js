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
console.log("top processes passed")
