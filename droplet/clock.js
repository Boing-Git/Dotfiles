.pragma library

// The week of the year for the desktop clock (Clock.qml), as ISO 8601 counts it: weeks start
// on Monday, and week 1 is the one with the year's first Thursday (so 29 Dec 2025 is in week 1
// of 2026, and 1 Jan 2027 in week 53 of 2026).
function week(d) {
    const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()))
    // to the Thursday of its week: that one's year is the week's year
    t.setUTCDate(t.getUTCDate() + 4 - (t.getUTCDay() || 7))
    const first = new Date(Date.UTC(t.getUTCFullYear(), 0, 1))
    return Math.ceil(((t - first) / 86400000 + 1) / 7)
}
