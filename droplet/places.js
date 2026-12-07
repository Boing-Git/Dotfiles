.pragma library

// Your apps' places: the first circles of Apps keep their places, so the way to one is the same
// every day (Droplet is used by its paths). An app keeps its place while you use it at least
// once a week; a place left free (or not filled yet) goes to the app you used most this week
// that has none, else to the next by name. Tree.qml keeps the result.
//   old   the ids kept last time, in their places
//   ids   every app there is (its desktop entry id), by name
//   used  id → seconds this week (screen time), or null when there's no screen time: then
//         nothing loses its place for going unused
//   n     how many places
// Returns the ids, place by place (fewer than n only when there are fewer apps).
function places(old, ids, used, n) {
    const have = {}
    for (const id of ids) have[id] = true
    const taken = {}
    const kept = (old || []).slice(0, n).map(id => {
        if (!have[id] || taken[id] || (used && !(used[id] > 0))) return null
        taken[id] = true
        return id
    })
    while (kept.length < n) kept.push(null)
    const byUse = used ? ids.filter(id => used[id] > 0).sort((a, b) => used[b] - used[a]) : []
    const next = []
    for (const id of byUse.concat(ids)) if (!taken[id]) { taken[id] = true; next.push(id) }
    return kept.map(id => id || next.shift() || null).filter(id => id)
}
