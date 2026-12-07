.pragma library

// A shape stretched by the music, each way round by its own pitch: the highest at 12 o'clock
// on the screen, the lowest at 6, the two sides alike. Droplet's Media circle (Bubble.qml) and
// Dial-E's album art (controlcenter/MediaPlayer.qml) wear it while something plays; one copy,
// linked next to each (a shell can't import above its own folder).
// `levels`: cava's bars (0..1, the lowest pitch first, Cava.qml); `amount`: how far the loudest
// stretches it (a share of its radius there); `n` points round. `base` (optional): the shape's
// own distance from the centre at those n angles, clockwise from straight up (m3shapes.js
// radii), times r; without it, a circle of radius r. `turn` (degrees, optional): how far the
// item it's drawn in is turned, so the pitches stay put on the screen while the shape spins.
// A smooth closed SVG path round (cx, cy), "" without levels.
function blob(cx, cy, r, levels, amount, n, base, turn) {
    const m = levels.length
    if (m === 0) return ""
    const spin = (turn || 0) * Math.PI / 180
    const pts = []
    for (let i = 0; i < n; i++) {
        // a: round the shape from its 12 o'clock; t: 0 at the screen's 12 o'clock, 1 at 6
        const a = i / n * 2 * Math.PI
        const s = ((a + spin) % (2 * Math.PI) + 2 * Math.PI) % (2 * Math.PI)
        const t = Math.abs((s + Math.PI) % (2 * Math.PI) - Math.PI) / Math.PI
        // the bar there (the highest at the top), between its two neighbours
        const f = (1 - t) * (m - 1), lo = Math.floor(f), hi = Math.min(m - 1, lo + 1)
        const v = Math.max(0, Math.min(1, levels[lo] + (levels[hi] - levels[lo]) * (f - lo)))
        const rr = r * (base ? base[i] : 1) * (1 + amount * v)
        pts.push([cx + rr * Math.sin(a), cy - rr * Math.cos(a)])
    }
    // through every point (Catmull-Rom, as cubic Béziers)
    const f2 = v => v.toFixed(2)
    let d = "M " + f2(pts[0][0]) + " " + f2(pts[0][1])
    for (let i = 0; i < n; i++) {
        const p0 = pts[(i + n - 1) % n], p1 = pts[i], p2 = pts[(i + 1) % n], p3 = pts[(i + 2) % n]
        d += " C " + f2(p1[0] + (p2[0] - p0[0]) / 6) + " " + f2(p1[1] + (p2[1] - p0[1]) / 6)
            + " " + f2(p2[0] - (p3[0] - p1[0]) / 6) + " " + f2(p2[1] - (p3[1] - p1[1]) / 6)
            + " " + f2(p2[0]) + " " + f2(p2[1])
    }
    return d + " Z"
}
