.pragma library
// The sums behind the clock widget's timer, stopwatch and alarm (Timekeeper.qml keeps their state).
// Checked by scripts/tests/timekeeper.test.js

var MINUTE = 60000   // (var: QML reads it)

// a stopwatch at `ms` that takes breaks: `work` minutes on, `rest` off, over and over (`rest` 0: none).
// `worked` leaves the breaks out, `left` is how long until it changes over
function split(ms, work, rest) {
    if (!rest) return { resting: false, worked: ms, left: 0 }
    const w = work * MINUTE, whole = w + rest * MINUTE
    const rounds = Math.floor(ms / whole), at = ms - rounds * whole
    return { resting: at >= w, worked: rounds * w + Math.min(at, w), left: (at >= w ? whole : w) - at }
}

// the next time (ms) the clock says `minutes` past midnight
function nextAlarm(minutes, now) {
    const d = new Date(now)
    d.setHours(0, minutes, 0, 0)
    if (d.getTime() <= now) { d.setDate(d.getDate() + 1); d.setHours(0, minutes, 0, 0) }
    return d.getTime()
}

// 65000 → "1:05", past an hour "1:01:05"; `down` (a countdown) rounds up, so it ends as it says 0:00
function clock(ms, down) {
    const s = down ? Math.ceil(ms / 1000) : Math.floor(ms / 1000), two = n => String(n).padStart(2, "0")
    const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60
    return (h ? h + ":" + two(m) : m) + ":" + two(s % 60)
}

// what typed digits set, in minutes: the timer's length ("25"), or for the alarm a time of day ("730", "0730"); -1 none (yet)
function typed(digits, alarm) {
    const n = Number(digits), h = Math.floor(n / 100), m = n % 100
    if (!alarm) return n >= 1 && n <= 180 ? n : -1
    return digits.length >= 3 && h < 24 && m < 60 ? h * 60 + m : -1
}

// how far a hand turned from angle `a` to `b` (degrees), the short way round
function turned(a, b) { return ((b - a) % 360 + 540) % 360 - 180 }
