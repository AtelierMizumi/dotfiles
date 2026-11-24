const assert = require("assert");
const Frecency = require("../../../quickshell/.config/quickshell/mizu/services/AppFrecency.js");

const MINUTE = 60 * 1000;
const HOUR = 60 * MINUTE;
const DAY = 24 * HOUR;
const NOW = 1_760_000_000_000;

// 1. parse handles empty, invalid JSON, malformed entries, negative values
assert.deepStrictEqual(Frecency.parse(""), Frecency.emptyState());
assert.deepStrictEqual(Frecency.parse("   \n "), Frecency.emptyState());
assert.deepStrictEqual(Frecency.parse("{not-valid-json"), Frecency.emptyState());
assert.deepStrictEqual(Frecency.parse('{"version":1,"apps":"bad"}'), Frecency.emptyState());

const parsedWeird = Frecency.parse(JSON.stringify({
    version: 99,
    apps: {
        "ok.desktop": { score: 2.5, count: 3, lastUsed: NOW - HOUR },
        "neg.desktop": { score: -5, count: -1, lastUsed: NOW },
        "nan.desktop": { score: "abc", count: 1, lastUsed: NOW },
        "zero.desktop": { score: 0, count: 2, lastUsed: NOW },
        "bad-obj": null
    }
}));
assert.strictEqual(parsedWeird.version, 1);
assert.deepStrictEqual(Object.keys(parsedWeird.apps), ["ok.desktop"]);
assert.strictEqual(parsedWeird.apps["ok.desktop"].score, 2.5);
assert.strictEqual(parsedWeird.apps["ok.desktop"].count, 3);

// 2. Unused entries stay in alphabetical idx order; sortEntries returns a new array preserving entry === refs
const alpha = { key: "alpha.desktop", idx: 0, name: "Alpha" };
const beta = { key: "beta.desktop", idx: 1, name: "Beta" };
const gamma = { key: "gamma.desktop", idx: 2, name: "Gamma" };
const delta = { key: "delta.desktop", idx: 3, name: "Delta" };
const entries = [alpha, beta, gamma, delta];

const unusedSorted = Frecency.sortEntries(entries, Frecency.emptyState(), NOW);
assert.notStrictEqual(unusedSorted, entries);
assert.deepStrictEqual(unusedSorted.map(e => e.key), ["alpha.desktop", "beta.desktop", "gamma.desktop", "delta.desktop"]);
for (let i = 0; i < entries.length; i++) {
    assert.strictEqual(unusedSorted[i], entries[i], "must preserve object identity for ScriptModel");
}

// 3. Recording a launch boosts an app above unused apps
let state = Frecency.emptyState();
state = Frecency.record(state, "gamma.desktop", NOW - 5 * MINUTE);
assert.strictEqual(state.apps["gamma.desktop"].count, 1);
const boostedSorted = Frecency.sortEntries(entries, state, NOW);
assert.strictEqual(boostedSorted[0], gamma);
assert.deepStrictEqual(boostedSorted.map(e => e.key), ["gamma.desktop", "alpha.desktop", "beta.desktop", "delta.desktop"]);

// 4. Balance checks
let balanced = Frecency.emptyState();
// Daily driver: 15 launches across the past 5 days, last used 24h ago
for (let i = 14; i >= 0; i--) {
    const t = NOW - (24 * HOUR) - i * (8 * HOUR);
    balanced = Frecency.record(balanced, "daily.desktop", t);
}
// 1-time app opened 5 minutes ago
balanced = Frecency.record(balanced, "recent1.desktop", NOW - 5 * MINUTE);
// 1-time app opened 3 days ago
balanced = Frecency.record(balanced, "old1.desktop", NOW - 3 * DAY);
// Stale app launched 15 times 28 days ago
for (let i = 14; i >= 0; i--) {
    const t = NOW - (28 * DAY) - i * HOUR;
    balanced = Frecency.record(balanced, "stale.desktop", t);
}
// App launched 4 times today (last used 2h ago)
for (let i = 3; i >= 0; i--) {
    const t = NOW - (2 * HOUR) - i * HOUR;
    balanced = Frecency.record(balanced, "today4.desktop", t);
}

const sDaily = Frecency.scoreOf(balanced, "daily.desktop", NOW);
const sToday4 = Frecency.scoreOf(balanced, "today4.desktop", NOW);
const sRecent1 = Frecency.scoreOf(balanced, "recent1.desktop", NOW);
const sOld1 = Frecency.scoreOf(balanced, "old1.desktop", NOW);
const sStale = Frecency.scoreOf(balanced, "stale.desktop", NOW);

assert.ok(sDaily > sRecent1, `daily (${sDaily}) should beat 1-time recent (${sRecent1})`);
assert.ok(sToday4 > sRecent1, `4x today (${sToday4}) should beat 1-time recent (${sRecent1})`);
assert.ok(sToday4 > sStale, `4x today (${sToday4}) should beat stale (${sStale})`);
assert.ok(sRecent1 > sOld1, `1-time 5m ago (${sRecent1}) should beat 1-time 3d ago (${sOld1})`);
assert.ok(sRecent1 > sStale, `1-time 5m ago (${sRecent1}) should beat 15x 28d ago (${sStale})`);

// 5. mergeStates preserves launches made before disk load finishes
let diskState = Frecency.record(Frecency.emptyState(), "alpha.desktop", NOW - 2 * DAY);
diskState = Frecency.record(diskState, "beta.desktop", NOW - HOUR);
let pendingState = Frecency.record(Frecency.emptyState(), "beta.desktop", NOW - 1000);
pendingState = Frecency.record(pendingState, "delta.desktop", NOW - 500);

const merged = Frecency.mergeStates(diskState, pendingState, NOW);
assert.strictEqual(merged.apps["alpha.desktop"].count, 1);
assert.strictEqual(merged.apps["beta.desktop"].count, 2);
assert.strictEqual(merged.apps["beta.desktop"].lastUsed, NOW - 1000);
assert.strictEqual(merged.apps["delta.desktop"].count, 1);
assert.ok(Frecency.scoreOf(merged, "beta.desktop", NOW) > Frecency.scoreOf(diskState, "beta.desktop", NOW));

// 6. prune drops stale negligible records and caps at maxApps
let crowded = Frecency.emptyState();
crowded = Frecency.record(crowded, "ancient.desktop", NOW - 365 * DAY);
for (let i = 0; i < 6; i++) {
    crowded = Frecency.record(crowded, `app${i}.desktop`, NOW - i * MINUTE);
}
const pruned = Frecency.prune(crowded, NOW, 4);
assert.strictEqual(pruned.apps["ancient.desktop"], undefined, "ancient negligible app must be pruned");
assert.strictEqual(Object.keys(pruned.apps).length, 4, "must cap at maxApps");
assert.ok(pruned.apps["app0.desktop"] !== undefined, "most recent app must survive cap");
assert.ok(pruned.apps["app3.desktop"] !== undefined, "top 4 must survive cap");
assert.strictEqual(pruned.apps["app5.desktop"], undefined, "lowest-ranked beyond cap must be dropped");

// 7. serialize -> parse round-trip integrity
const roundTripped = Frecency.parse(Frecency.serialize(balanced));
assert.deepStrictEqual(roundTripped, balanced);

console.log("app frecency passed");
