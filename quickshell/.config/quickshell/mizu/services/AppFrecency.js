// Balanced frequency + recency (frecency) ranking for the app launcher.
// Pure JS so both AppSource.qml and Node unit tests run the exact same math.

const HALF_LIFE_MS = 7 * 24 * 60 * 60 * 1000
const RECENT_HALF_LIFE_MS = 12 * 60 * 60 * 1000
const FREQ_WEIGHT = 2.2
const RECENT_WEIGHT = 2.6
const MIN_SCORE = 0.05
const MAX_APPS = 120

function emptyState() {
    return { version: 1, apps: {} }
}

function sanitizeRecord(raw) {
    if (!raw || typeof raw !== "object")
        return null
    const score = Number(raw.score)
    const count = Number(raw.count)
    const lastUsed = Number(raw.lastUsed)
    if (!Number.isFinite(score) || score <= 0)
        return null
    if (!Number.isFinite(lastUsed) || lastUsed < 0)
        return null
    const cleanCount = Number.isFinite(count) && count > 0 ? Math.floor(count) : 1
    return { score: score, count: cleanCount, lastUsed: lastUsed }
}

function parse(rawText) {
    if (typeof rawText !== "string" || rawText.trim() === "")
        return emptyState()
    let parsed
    try {
        parsed = JSON.parse(rawText)
    } catch (_err) {
        return emptyState()
    }
    if (!parsed || typeof parsed !== "object" || !parsed.apps || typeof parsed.apps !== "object" || Array.isArray(parsed.apps))
        return emptyState()
    const apps = {}
    const keys = Object.keys(parsed.apps)
    for (let i = 0; i < keys.length; i++) {
        const k = keys[i]
        const rec = sanitizeRecord(parsed.apps[k])
        if (rec)
            apps[k] = rec
    }
    return { version: 1, apps: apps }
}

function serialize(state) {
    const clean = { version: 1, apps: {} }
    if (state && state.apps && typeof state.apps === "object") {
        const keys = Object.keys(state.apps)
        for (let i = 0; i < keys.length; i++) {
            const k = keys[i]
            const rec = sanitizeRecord(state.apps[k])
            if (rec)
                clean.apps[k] = rec
        }
    }
    return JSON.stringify(clean)
}

function decayFactor(fromMs, toMs) {
    const dt = toMs - fromMs
    if (!(dt > 0))
        return 1
    return Math.pow(0.5, dt / HALF_LIFE_MS)
}

function rankScore(rec, nowMs) {
    if (!rec || !(rec.score > 0))
        return 0
    const now = Number.isFinite(nowMs) ? nowMs : 0
    const last = Number.isFinite(rec.lastUsed) ? rec.lastUsed : 0
    const dt = Math.max(0, now - last)
    const decayedFreq = rec.score * Math.pow(0.5, dt / HALF_LIFE_MS)
    const freqTerm = Math.log1p(decayedFreq) * FREQ_WEIGHT
    const recencyTerm = RECENT_WEIGHT * Math.pow(0.5, dt / RECENT_HALF_LIFE_MS)
    return freqTerm + recencyTerm
}

function scoreOf(state, key, nowMs) {
    if (!key || !state || !state.apps)
        return 0
    return rankScore(state.apps[key], nowMs)
}

function prune(state, nowMs, maxApps) {
    const cap = Number.isFinite(maxApps) && maxApps > 0 ? Math.floor(maxApps) : MAX_APPS
    const srcApps = state && state.apps && typeof state.apps === "object" ? state.apps : {}
    const candidates = []
    const keys = Object.keys(srcApps)
    for (let i = 0; i < keys.length; i++) {
        const k = keys[i]
        const rec = sanitizeRecord(srcApps[k])
        if (!rec)
            continue
        const s = rankScore(rec, nowMs)
        if (s >= MIN_SCORE)
            candidates.push({ key: k, rec: rec, rank: s })
    }
    if (candidates.length > cap) {
        candidates.sort((a, b) => b.rank - a.rank || b.rec.lastUsed - a.rec.lastUsed)
        candidates.length = cap
    }
    const apps = {}
    for (let i = 0; i < candidates.length; i++) {
        const item = candidates[i]
        apps[item.key] = {
            score: item.rec.score,
            count: item.rec.count,
            lastUsed: item.rec.lastUsed
        }
    }
    return { version: 1, apps: apps }
}

function record(state, key, nowMs) {
    if (!key)
        return state || emptyState()
    const now = Number.isFinite(nowMs) ? nowMs : Date.now()
    const srcApps = state && state.apps && typeof state.apps === "object" ? state.apps : {}
    const nextApps = {}
    const keys = Object.keys(srcApps)
    for (let i = 0; i < keys.length; i++) {
        const k = keys[i]
        const rec = sanitizeRecord(srcApps[k])
        if (rec)
            nextApps[k] = rec
    }
    const prev = nextApps[key]
    if (prev) {
        const factor = decayFactor(prev.lastUsed, now)
        const targetTime = Math.max(prev.lastUsed, now)
        nextApps[key] = {
            score: prev.score * factor + 1.0,
            count: prev.count + 1,
            lastUsed: targetTime
        }
    } else {
        nextApps[key] = {
            score: 1.0,
            count: 1,
            lastUsed: now
        }
    }
    return prune({ version: 1, apps: nextApps }, now, MAX_APPS)
}

function mergeStates(diskState, pendingState, nowMs) {
    const now = Number.isFinite(nowMs) ? nowMs : Date.now()
    const mergedApps = {}
    const dApps = diskState && diskState.apps ? diskState.apps : {}
    const pApps = pendingState && pendingState.apps ? pendingState.apps : {}

    const dKeys = Object.keys(dApps)
    for (let i = 0; i < dKeys.length; i++) {
        const k = dKeys[i]
        const rec = sanitizeRecord(dApps[k])
        if (rec)
            mergedApps[k] = rec
    }

    const pKeys = Object.keys(pApps)
    for (let i = 0; i < pKeys.length; i++) {
        const k = pKeys[i]
        const pRec = sanitizeRecord(pApps[k])
        if (!pRec)
            continue
        const dRec = mergedApps[k]
        if (dRec) {
            const targetTime = Math.max(dRec.lastUsed, pRec.lastUsed, now)
            const dScore = dRec.score * decayFactor(dRec.lastUsed, targetTime)
            const pScore = pRec.score * decayFactor(pRec.lastUsed, targetTime)
            mergedApps[k] = {
                score: dScore + pScore,
                count: dRec.count + pRec.count,
                lastUsed: Math.max(dRec.lastUsed, pRec.lastUsed)
            }
        } else {
            mergedApps[k] = pRec
        }
    }
    return prune({ version: 1, apps: mergedApps }, now, MAX_APPS)
}

function sortEntries(entries, state, nowMs) {
    if (!Array.isArray(entries) || entries.length === 0)
        return []
    const now = Number.isFinite(nowMs) ? nowMs : Date.now()
    const out = entries.slice()
    out.sort((a, b) => {
        const sb = scoreOf(state, b.key, now)
        const sa = scoreOf(state, a.key, now)
        if (sb !== sa)
            return sb - sa
        return a.idx - b.idx
    })
    return out
}

if (typeof module !== "undefined") {
    module.exports = {
        HALF_LIFE_MS,
        RECENT_HALF_LIFE_MS,
        FREQ_WEIGHT,
        RECENT_WEIGHT,
        MIN_SCORE,
        MAX_APPS,
        emptyState,
        parse,
        serialize,
        record,
        mergeStates,
        rankScore,
        scoreOf,
        prune,
        sortEntries
    }
}
