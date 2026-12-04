.pragma library

// A pie slice, as Sensu draws its controls (Sensu: One-Hand Controls by Piyush M.,
// https://play.google.com/store/apps/details?id=com.piyush.pie): the ring between radii
// `ri` and `ro` around (cx, cy), centred on `midDeg` and `sweepDeg` wide (0° right, 90°
// down), with a channel `gap` px wide to its neighbours (the same width at every radius)
// and its corners rounded by `r` px (`rEnd`, if given, for the two at the clockwise end:
// an M3E slider's track is 2 px round beside its handle). Returns an SVG path, "" when it
// doesn't fit.
function path(cx, cy, ri, ro, midDeg, sweepDeg, gap, r, rEnd) {
    const rad = Math.PI / 180
    const a0 = rr => (midDeg - sweepDeg / 2) * rad + gap / 2 / rr
    const a1 = rr => (midDeg + sweepDeg / 2) * rad - gap / 2 / rr
    const pt = (rr, a) => (cx + rr * Math.cos(a)).toFixed(2) + " " + (cy + rr * Math.sin(a)).toFixed(2)
    const innerArc = (a1(ri) - a0(ri)) * ri
    if (ro <= ri || innerArc <= 0) return ""
    if (rEnd === undefined) rEnd = r
    const most = Math.max(r, rEnd)
    const fit = Math.min(1, (ro - ri) / 2 / Math.max(most, 1e-9), innerArc / Math.max(r + rEnd, 1e-9))
    const r1 = Math.max(0, rEnd * fit)
    r = Math.max(0, r * fit)
    return "M " + pt(ri + r, a0(ri + r))
        + " L " + pt(ro - r, a0(ro - r))
        + " Q " + pt(ro, a0(ro)) + " " + pt(ro, a0(ro) + r / ro)
        + " A " + ro + " " + ro + " 0 0 1 " + pt(ro, a1(ro) - r1 / ro)
        + " Q " + pt(ro, a1(ro)) + " " + pt(ro - r1, a1(ro - r1))
        + " L " + pt(ri + r1, a1(ri + r1))
        + " Q " + pt(ri, a1(ri)) + " " + pt(ri, a1(ri) - r1 / ri)
        + " A " + ri + " " + ri + " 0 0 0 " + pt(ri, a0(ri) + r / ri)
        + " Q " + pt(ri, a0(ri)) + " " + pt(ri + r, a0(ri + r)) + " Z"
}
