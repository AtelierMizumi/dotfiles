.pragma library

// Argv for starting an app from the shell through niri. `niri msg action spawn -- <argv>` makes niri start the child in
// its own app-niri-*.scope under app.slice; a child started directly by qs inherits qs's scope, so one OOM kill or one
// CPU weight would cover the shell and every app it opened. Pure functions, no QML types, so the node tests can load them.
//
// Each function returns the argv to hand to Quickshell.execDetached, or null when the caller must do its own launch
// (see AppSource.launch: app.execute()). null means: no niri socket (not under niri), nothing to run, or a
// runInTerminal entry, whose terminal wrapper Quickshell adds in execute() and this helper does not reproduce.

const NIRI_SPAWN = ["niri", "msg", "action", "spawn", "--"]

// argv: the command to run, its arguments after it (already split, so no shell parsing happens here).
// niriSocket: the value of NIRI_SOCKET; empty means niri is not running.
function niriSpawnArgv(argv, niriSocket) {
    if (!niriSocket || !Array.isArray(argv) || argv.length === 0)
        return null
    for (const part of argv) {
        if (typeof part !== "string" || part === "")
            return null
    }
    return NIRI_SPAWN.concat(argv)
}

// app: a Quickshell DesktopEntry (or any object with `command` and `runInTerminal`); its `command` list is already the
// Exec line with field codes removed.
function appSpawnArgv(app, niriSocket) {
    if (!app || app.runInTerminal)
        return null
    return niriSpawnArgv(app.command, niriSocket)
}
