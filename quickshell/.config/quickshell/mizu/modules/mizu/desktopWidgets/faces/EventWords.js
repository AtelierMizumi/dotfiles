// How far away a calendar entry is, in words. `diff` is in days from today (EventMath.diffTo), `ev` { kind, done }.

function when(ev, diff, vietnamese) {
    const t = (en, vi) => vietnamese ? vi : en
    if (ev.kind === "deadline" && ev.done)
        return t("Done", "Đã xong")
    if (diff === 0)
        return t("Today", "Hôm nay")
    if (diff === 1)
        return t("Tomorrow", "Ngày mai")
    const n = Math.abs(diff)
    const span = n < 21 ? t(n + (n === 1 ? " day" : " days"), n + " ngày")
        : (n < 120 ? t(Math.round(n / 7) + " weeks", Math.round(n / 7) + " tuần") : t(Math.round(n / 30.44) + " months", Math.round(n / 30.44) + " tháng"))
    if (diff > 0)
        return t("in " + span, "còn " + span)
    if (ev.kind === "deadline")
        return t(span + " late", "trễ " + span)
    return diff === -1 ? t("Yesterday", "Hôm qua") : t(span + " ago", span + " trước")
}

function month(date, vietnamese) {
    return vietnamese ? "Tháng " + (date.getMonth() + 1) + ", " + date.getFullYear()
        : ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"][date.getMonth()] + " " + date.getFullYear()
}

if (typeof module !== "undefined") module.exports = { when, month }
