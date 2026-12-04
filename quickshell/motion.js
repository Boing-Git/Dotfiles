.pragma library

// Dial-E's motion: M3E's springs, in the format every shell's motion.js shares
// (shared/settings/README.md). The Motion editor (Settings → Motion) reads it and rewrites the
// numbers; Dial-E reloads to use them. variables.js hands them out as
// Vars.springs.<standard|expressive>.<fast|default|slow>.<spatial|effects> and Vars.shakeSpring,
// and makes its curves from them (Vars.expressiveFastSpatial, …).
//   a spring: { stiffness, dampingRatio }   higher stiffness = faster; damping ratio 1 = no bounce
// One value per line. `// ── name ──` starts a group; the comment right above a value says what
// it moves.

const springs = {
    // ── Standard ──
    // Quick moves that shouldn't bounce: the dragged ghost, the corner whispers, the lock's beads.
    standardFastSpatial:      { stiffness: 2150, dampingRatio: 0.38 },
    // Quick colour and opacity changes with no bounce (the standard set's).
    standardFastEffects:      { stiffness: 3800, dampingRatio: 1 },
    // Standard moves of a medium size.
    standardDefaultSpatial:   { stiffness: 700, dampingRatio: 0.9 },
    // Standard fades of a medium length.
    standardDefaultEffects:   { stiffness: 1600, dampingRatio: 1 },
    // Large standard moves, across the screen.
    standardSlowSpatial:      { stiffness: 300, dampingRatio: 0.9 },
    // Slow standard fades.
    standardSlowEffects:      { stiffness: 800, dampingRatio: 1 },

    // ── Expressive ──
    // Size and position changes: tiles, knobs, rings and bands growing and moving. It overshoots a little, then settles.
    expressiveFastSpatial:    { stiffness: 800, dampingRatio: 0.6 },
    // Colour and opacity changes, everywhere in Dial-E: no overshoot.
    expressiveFastEffects:    { stiffness: 3800, dampingRatio: 1 },
    // Bigger moves, like a dial opening: slower, with a gentler overshoot.
    expressiveDefaultSpatial: { stiffness: 380, dampingRatio: 0.7 },
    // Slower fades: cards and labels coming and going.
    expressiveDefaultEffects: { stiffness: 1600, dampingRatio: 1 },
    // The slowest expressive move.
    expressiveSlowSpatial:    { stiffness: 200, dampingRatio: 0.8 },
    // The slowest fades: big surfaces.
    expressiveSlowEffects:    { stiffness: 800, dampingRatio: 1 },

    // ── Shake ──
    // A shake (a search with no match, a knob pulled past its end): kicked sideways and left to ring out.
    shake:                    { stiffness: 2000, dampingRatio: 0.12 },
};
