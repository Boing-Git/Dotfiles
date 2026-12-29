.pragma library

// Puffy's motion: its curves and the length its moves take, in the format every shell's
// motion.js shares (shared/settings/README.md). The Motion editor (Settings → Motion Editor) reads
// it and rewrites the numbers; Puffy reloads to use them. Vars.qml hands them out as
// Vars.custom<Name> (with the 1, 1 end point Qt's BezierSpline needs) and Vars.animationDuration.
//   a curve:  { bezier: [x1, y1, x2, y2] }   from (0, 0) to (1, 1)
//   a length: { duration: ms }
// One value per line. `// ── name ──` starts a group; the comment right above a value says what
// it moves.

const curves = {
    // ── Standard ──
    // Moves that start and end on screen: panels resizing, highlights and pills sliding along.
    standard:              { bezier: [0.2, 0, 0, 1] },
    // Things coming in, on the standard set: fast, then slowing to a stop.
    standardDecelerate:    { bezier: [0, 0, 0, 1] },
    // Things leaving, on the standard set: slow, then speeding away.
    standardAccelerate:    { bezier: [0.3, 0, 1, 1] },

    // ── Emphasized ──
    // Things coming in: panels, menus and pop-ups opening.
    emphasizedDecelerate:  { bezier: [0.05, 0.7, 0.1, 1] },
    // Things leaving: panels, menus and pop-ups closing.
    emphasizedAccelerate:  { bezier: [0.3, 0, 0.8, 0.15] },

    // ── Expressive ──
    // Small moves with a lively overshoot.
    expressiveSpatialFast: { bezier: [0.42, 1.67, 0.21, 0.9] },
    // Panels opening and closing, and moves inside an open one, with a soft overshoot.
    expressiveSpatialSlow: { bezier: [0.39, 1.29, 0.35, 0.98] },
};

const durations = {
    // ── Length ──
    // How long Puffy's moves take: every animation that runs on the base length (a few keep lengths of their own).
    base:                  { duration: 240 },
};

// how far into its length (0..1) a curve first reaches the end: what a panel holds comes in then
function lands(bezier) {
    const at = (t, a, b) => 3 * t * (1 - t) * ((1 - t) * a + t * b) + t * t * t
    for (let t = 0; t < 1; t += 0.01)
        if (at(t, bezier[1], bezier[3]) >= 0.99) return at(t, bezier[0], bezier[2])
    return 1
}
