// Launch argv for apps started from the Mizu shell (quickshell/.config/quickshell/mizu/services/AppLaunch.js): each
// app goes through `niri msg action spawn --`, so niri gives it its own app-niri-*.scope. Anything that cannot take that
// path returns null and the caller falls back to Quickshell's own launch. Run: node launch_argv_unit.js
const fs = require("fs")
const assert = require("assert")
const locate = require("../lib/locate.js")

const src = fs.readFileSync(locate("services/AppLaunch.js"), "utf8").replace(".pragma library", "")
const L = {}
new Function("L", src + ";L.niriSpawnArgv=niriSpawnArgv;L.appSpawnArgv=appSpawnArgv;")(L)

const SOCK = "/run/user/1000/niri.Wayland-1.1234.sock"
const NIRI = ["niri", "msg", "action", "spawn", "--"]

// wraps argv: every argument after `--` reaches niri unchanged, field codes and all
assert.deepStrictEqual(L.niriSpawnArgv(["zen-browser", "--new-window"], SOCK), NIRI.concat(["zen-browser", "--new-window"]))
assert.deepStrictEqual(L.niriSpawnArgv(["xdg-open", "https://example.com/?a=1&b=2"], SOCK),
    NIRI.concat(["xdg-open", "https://example.com/?a=1&b=2"]))

// no niri socket (not running under niri, or NIRI_SOCKET unset): no wrapper
assert.strictEqual(L.niriSpawnArgv(["xdg-open", "x"], ""), null)
assert.strictEqual(L.niriSpawnArgv(["xdg-open", "x"], undefined), null)
assert.strictEqual(L.niriSpawnArgv(["xdg-open", "x"], null), null)

// nothing to run: no wrapper (execute() / the caller decides)
assert.strictEqual(L.niriSpawnArgv([], SOCK), null)
assert.strictEqual(L.niriSpawnArgv(undefined, SOCK), null)
assert.strictEqual(L.niriSpawnArgv("zen-browser", SOCK), null)
assert.strictEqual(L.niriSpawnArgv(["", "--x"], SOCK), null)

// the input array is not changed
const input = ["discord"]
L.niriSpawnArgv(input, SOCK)
assert.deepStrictEqual(input, ["discord"])

// a DesktopEntry-shaped object: its command list is used as is
assert.deepStrictEqual(L.appSpawnArgv({ command: ["steam", "-silent"], runInTerminal: false }, SOCK),
    NIRI.concat(["steam", "-silent"]))

// runInTerminal entries stay on app.execute(): the terminal wrapper is Quickshell's job
assert.strictEqual(L.appSpawnArgv({ command: ["htop"], runInTerminal: true }, SOCK), null)

// an entry without a command (a broken .desktop file) falls back as well
assert.strictEqual(L.appSpawnArgv({ command: [], runInTerminal: false }, SOCK), null)
assert.strictEqual(L.appSpawnArgv({ runInTerminal: false }, SOCK), null)
assert.strictEqual(L.appSpawnArgv(null, SOCK), null)

// without niri the entry falls back too
assert.strictEqual(L.appSpawnArgv({ command: ["steam"], runInTerminal: false }, ""), null)

console.log("ok launch_argv_unit")
