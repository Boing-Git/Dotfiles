.pragma library
// The sums behind the small desktop cards. Checked by scripts/tests/desktop-cards.test.js

// open-meteo's weather code (WMO) → [a Material symbol, words]
function sky(code, day) {
    if (code === 0) return [day ? "sunny" : "clear_night", "Clear"]
    if (code <= 2) return [day ? "partly_cloudy_day" : "partly_cloudy_night", "Partly cloudy"]
    if (code === 3) return ["cloud", "Cloudy"]
    if (code <= 48) return ["foggy", "Fog"]
    if (code <= 57) return ["rainy_light", "Drizzle"]
    if (code <= 67) return ["rainy", "Rain"]
    if (code <= 77) return ["weather_snowy", "Snow"]
    if (code <= 82) return ["rainy_heavy", "Showers"]
    if (code <= 86) return ["weather_snowy", "Snow showers"]
    return ["thunderstorm", "Thunderstorm"]
}

// a date as its own key, in the time here: 2026-12-28
function day(date) { return date.getFullYear() + "-" + String(date.getMonth() + 1).padStart(2, "0") + "-" + String(date.getDate()).padStart(2, "0") }
// the week `date` is in, from Sunday: [{ key, letter, today }]
function week(date) {
    return ["S", "M", "T", "W", "T", "F", "S"].map((letter, i) => {
        const d = new Date(date.getFullYear(), date.getMonth(), date.getDate() - date.getDay() + i)
        return { key: day(d), letter: letter, today: i === date.getDay() }
    })
}
// how many glasses a day, with `date`'s changed by `by`; only the last two weeks are kept
function drink(counts, date, by) {
    const out = {}, first = day(new Date(date.getFullYear(), date.getMonth(), date.getDate() - 13)), k = day(date)
    for (const d in counts) if (d >= first) out[d] = counts[d]
    out[k] = Math.max(0, (out[k] || 0) + by)
    return out
}
