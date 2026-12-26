import Quickshell
import Quickshell.Io
import QtQuick
import qs.modules.common
import "AppFrecency.js" as Frecency
import "AppLaunch.js" as Launch

// The system side of the App Launcher — every installed .desktop
// application, via Quickshell's own DesktopEntries index (no shelling
// out, unlike QuickSource.qml's nmcli/bluetoothctl/wpctl calls: this
// one's a real Quickshell API). The Apps screen (LauncherFace.qml) stays
// pure UI; it hands this file a query string and reads back an ordered
// list of matches to draw as tiles.
//
// Built to be cheap to ask, because the Apps screen asks on every key:
//
//   - `entries`: ONE plain object per app, built once (and again only when
//     apps are installed / removed), name-sorted, carrying the lower-cased
//     search fields. Typing never touches the DesktopEntry objects again
//     (each read of one is a trip into C++), it just compares strings.
//   - the objects are STABLE: the same app is the same object every time, so
//     a ScriptModel can tell which tiles stay and which come and go (see
//     LauncherFace.qml) instead of tearing down and rebuilding the whole grid
//     per letter.
//   - `iconFor()` remembers every icon path it has looked up.
Scope {
    id: root

    property string query: ""

    // Plain-JS scratch that must NOT be a reactive property: the ranking and
    // icon caches are written while a binding is being evaluated, and writing
    // a property from inside a binding that read it is a binding loop. Changing
    // the *fields* of this one object notifies nobody.
    readonly property var _cache: ({
        rankKey: "", rankSrc: null, rankRev: -1, rankVal: [],
        iconSrc: null, icons: ({}),
        usage: Frecency.emptyState(),
        pendingUsage: Frecency.emptyState(),
        orderNowMs: Date.now()
    })

    readonly property string _usageScript: Directories.script("state/app-usage-state.sh")
    property bool _usageLoaded: false
    property int _usageRev: 0

    // Every non-hidden, non-NoDisplay application on the system
    // (DesktopEntries.applications already filters those out), name-sorted
    // so there's a stable base order to rank from. `.values` views the
    // ObjectModel as a real reactive JS list, so this is meant to keep itself in
    // sync if apps are installed/removed while the shell is running.
    //
    // That was not enough on its own: an app added to ~/.local/share/applications
    // after the shell started stayed missing from the Apps screen until the shell
    // was reloaded. So the list is also re-read, on purpose, in two places that do
    // not depend on the binding noticing (`sync()` below): when the model says its
    // values changed, and every time the Apps screen opens. `_rev` is only there to
    // make this binding run again when `sync()` finds the apps differ from the ones
    // the list was last built from.
    property int _rev: 0
    readonly property var _baseEntries: {
        root._rev
        return root.buildEntries(DesktopEntries.applications.values)
    }

    // Default launcher order: frequently + recently used apps first (balanced
    // frecency), followed by unused apps in alphabetical A-Z order.
    readonly property var entries: {
        root._usageRev
        return Frecency.sortEntries(root._baseEntries, root._cache.usage, root._cache.orderNowMs)
    }

    // The apps (their desktop ids, in the model's order) the list was last built
    // from. Plain scratch, like `_cache`: not reactive.
    function signatureOf(list) {
        let sig = list.length + ":"
        for (let i = 0; i < list.length; i++)
            sig += (list[i].id || list[i].name || "") + "|"
        return sig
    }

    // Re-reads the system's apps and rebuilds `entries` if they are not the ones it
    // was built from. Cheap when nothing changed (one pass over the ids); no rebuild
    // and no new objects then, so the grid keeps its tiles. Also refreshes recency
    // decay when at least a minute has passed since the last sort timestamp.
    function sync() {
        const sig = root.signatureOf(DesktopEntries.applications.values)
        if (sig !== root._cache.sig)
            root._rev++
        const now = Date.now()
        if (now - root._cache.orderNowMs >= 60000) {
            root._cache.orderNowMs = now
            root._usageRev++
        }
    }

    // The model says its apps changed: make sure the list followed. Deferred a beat so
    // the binding above gets to rebuild first; `sync()` then finds nothing to do (the
    // normal case) and only steps in when the binding did not.
    Connections {
        target: DesktopEntries.applications

        function onValuesChanged() {
            Qt.callLater(root.sync)
        }
    }

    // The same apps as plain DesktopEntry objects (what this file used to
    // hand out); kept for anything that still wants them.
    readonly property var allApps: root.entries.map(e => e.app)

    // Matches for the current query, best match first. Empty query ->
    // empty list on purpose: the results card only shows up once
    // you've actually typed something.
    readonly property var results: root.query.length === 0 ? [] : root.rank(root.query)

    function buildEntries(list) {
        root._cache.sig = root.signatureOf(list)
        const apps = list.slice()
        apps.sort((a, b) => a.name.localeCompare(b.name))
        const seen = ({})
        const out = new Array(apps.length)
        for (let i = 0; i < apps.length; i++) {
            const a = apps[i]
            let kw = ""
            const kws = a.keywords || []
            for (const k of kws)
                kw += k + "\n"
            const name = a.name || ""
            const generic = a.genericName || ""
            // A key the grid can tell apps apart by. Desktop ids are unique; the
            // counter is only there so a odd duplicate can never collide.
            let key = a.id || (name + "\u0001" + (a.icon || ""))
            if (seen[key] !== undefined)
                key = key + "#" + (++seen[key])
            else
                seen[key] = 0
            out[i] = {
                key: key,
                idx: i,
                app: a,
                name: name,
                icon: a.icon || "",
                generic: generic,
                nameL: name.toLowerCase(),
                genericL: generic.toLowerCase(),
                keywordsL: kw.toLowerCase(),
                commentL: (a.comment || "").toLowerCase()
            }
        }
        return out
    }

    // Matches (as the entries above), best first. The result for the last query
    // is remembered, so asking twice for the same text costs nothing.
    function rankEntries(q) {
        const needle = (q || "").toLowerCase().trim()
        if (needle === "")
            return []
        const list = root._baseEntries
        const c = root._cache
        if (c.rankSrc === list && c.rankKey === needle && c.rankRev === root._usageRev)
            return c.rankVal
        const nowMs = Date.now()
        const scored = []
        for (let i = 0; i < list.length; i++) {
            const s = root.scoreEntry(list[i], needle)
            if (s > 0)
                scored.push({ e: list[i], s: s })
        }
        // Match strength leads; balanced frecency breaks ties, then A-Z idx.
        scored.sort((a, b) =>
            b.s - a.s
            || Frecency.scoreOf(c.usage, b.e.key, nowMs) - Frecency.scoreOf(c.usage, a.e.key, nowMs)
            || a.e.idx - b.e.idx)
        const out = scored.map(x => x.e)
        c.rankSrc = list
        c.rankKey = needle
        c.rankRev = root._usageRev
        c.rankVal = out
        return out
    }

    // Same answer rankEntries() gives, as DesktopEntry objects.
    function rank(q) {
        return root.rankEntries(q).map(e => e.app)
    }

    // Higher is better; 0 means "doesn't match". Cheapest/most-likely
    // field checked first — an app whose *name* starts with what you
    // typed is almost always the one you meant, so that outranks a
    // hit buried in another app's long description. `needle` is already
    // lower-cased and trimmed.
    function scoreEntry(e, needle) {
        const name = e.nameL
        if (name === needle)
            return 100
        if (name.startsWith(needle))
            return 80
        if (name.includes(needle))
            return 60

        const generic = e.genericL
        if (generic.startsWith(needle))
            return 45
        if (generic.includes(needle))
            return 35

        if (e.keywordsL.includes(needle))
            return 25

        if (e.commentL.includes(needle))
            return 10

        return 0
    }

    // The icon file for an icon name, looked up once. Every tile asks for it, and
    // asking the icon theme costs a trip through its directories each time.
    // Forgotten whenever the list of apps is rebuilt.
    function iconFor(name) {
        if (!name)
            return ""
        const c = root._cache
        if (!c.iconCache) {
            c.iconCache = ({})
        }
        let p = c.iconCache[name]
        if (p === undefined) {
            p = Quickshell.iconPath(name, "application-x-executable")
            c.iconCache[name] = p
        }
        return p
    }

    function _keyForApp(app) {
        if (!app)
            return ""
        const list = root._baseEntries
        for (let i = 0; i < list.length; i++) {
            if (list[i].app === app)
                return list[i].key
        }
        return app.id || ((app.name || "") + "\u0001" + (app.icon || ""))
    }

    function _warmIcons() {
        const list = root.entries
        const limit = Math.min(20, list.length)
        for (let i = 0; i < limit; i++)
            root.iconFor(list[i].icon)
    }

    function _restoreUsage(raw) {
        const now = Date.now()
        const disk = Frecency.parse(raw)
        const pending = root._cache.pendingUsage
        const hasPending = pending && pending.apps && Object.keys(pending.apps).length > 0
        root._cache.usage = hasPending ? Frecency.mergeStates(disk, pending, now) : Frecency.prune(disk, now)
        root._cache.pendingUsage = Frecency.emptyState()
        root._cache.orderNowMs = now
        root._usageLoaded = true
        root._usageRev++
        Qt.callLater(root._warmIcons)
        if (hasPending)
            usageSaver.save(Frecency.serialize(root._cache.usage))
    }

    function recordLaunch(app) {
        const key = root._keyForApp(app)
        if (!key)
            return
        const now = Date.now()
        root._cache.usage = Frecency.record(root._cache.usage, key, now)
        if (!root._usageLoaded)
            root._cache.pendingUsage = Frecency.record(root._cache.pendingUsage, key, now)
        root._cache.orderNowMs = now
        root._usageRev++
        if (root._usageLoaded)
            usageSaver.save(Frecency.serialize(root._cache.usage))
    }

    // Runs once, at startup.
    Process {
        running: true
        command: ["sh", root._usageScript, "load"]
        stdout: StdioCollector {
            onStreamFinished: root._restoreUsage(text)
        }
    }

    // Fire-and-forget save, queuing at most one pending snapshot behind an in-flight save.
    Process {
        id: usageSaver

        property var pending: null

        function save(json) {
            if (usageSaver.running) {
                usageSaver.pending = json
                return
            }
            usageSaver.pending = null
            usageSaver.exec(["sh", root._usageScript, "save", json])
        }

        onExited: {
            if (usageSaver.pending !== null) {
                const json = usageSaver.pending
                usageSaver.pending = null
                usageSaver.exec(["sh", root._usageScript, "save", json])
            }
        }
    }

    // Runs the app and records the launch for frecency ranking. The app goes through
    // `niri msg action spawn --` so niri gives it its own app-niri-*.scope in app.slice,
    // not the shell's scope (see AppLaunch.js). DesktopEntry.command holds the Exec line
    // split into arguments with field codes removed. Without niri, or for a runInTerminal
    // entry, Quickshell's own DesktopEntry.execute() does the launch.
    function launch(app) {
        if (!app)
            return
        root.recordLaunch(app)
        const argv = Launch.appSpawnArgv(app, Quickshell.env("NIRI_SOCKET"))
        if (argv)
            Quickshell.execDetached(argv)
        else
            app.execute()
    }
}
