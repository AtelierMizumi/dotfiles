function clean(value) {
    return Number.isFinite(value) ? Math.max(0, value) : 0
}

function append(samples, down, up, limit) {
    return samples.concat([{ down: clean(down), up: clean(up) }]).slice(-limit)
}

function peak(samples) {
    return samples.reduce((max, sample) => Math.max(max, sample.down, sample.up), 1)
}

if (typeof module !== "undefined") module.exports = { append, peak }
