.pragma library

// Spotlight's motion, in the format every shell's motion.js shares (shared/settings/README.md).
// The Settings app (Spotlight → Motion) reads it and rewrites the numbers; Spotlight reloads to use
// them. The numbers are the design's own: M3 Expressive's fast, default and slow springs.
//   a spring: { stiffness, dampingRatio }   higher stiffness = faster; damping ratio 1 = no bounce
// One value per line. `// ── name ──` starts a group; the comment right above a value says what
// it moves.

const springs = {
    // ── Pieces ──
    // A piece arriving: it turns as it comes up, and settles a little past its place.
    arrive:          { stiffness: 200, dampingRatio: 0.8 },
    // A piece changing size: the search field growing into a list, the middle piece into a wallpaper's own shape.
    resize:          { stiffness: 380, dampingRatio: 0.8 },
    // A piece's corners: rounder while you press it, or when a switch is on.
    corners:         { stiffness: 800, dampingRatio: 0.6 },

    // ── Items ──
    // The items and the types rolling by as you scroll or type.
    roll:            { stiffness: 420, dampingRatio: 0.78 },
    // The cookie behind an icon turning into the next type's.
    cookie:          { stiffness: 380, dampingRatio: 0.8 },

    // ── Controls ──
    // The search field turning into a slider, a switch or a list, and a switch's knob.
    control:         { stiffness: 800, dampingRatio: 0.6 },
    // The shake when nothing matches, or the password is wrong.
    shake:           { stiffness: 1400, dampingRatio: 0.16 },
};

const curves = {
    // ── Leaving ──
    // A piece leaving: slow off the mark, then gone.
    leave:           { bezier: [0.3, 0, 0.8, 0.15] },
};

const durations = {
    // ── Leaving ──
    // How long a piece takes to leave.
    leaveTime:       { duration: 440 },
    // The wait between one piece setting off and the next.
    stagger:         { duration: 70 },

    // ── Fading ──
    // Colours and words fading from one to the next. They never bounce.
    fade:            { duration: 160 },
};
