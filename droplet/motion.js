.pragma library

// Droplet's motion: its springs, in the format every shell's motion.js shares
// (shared/settings/README.md). The Motion editor (Droplet: Tools → Motion) reads it and rewrites
// the numbers; Droplet reloads to use them. Bubble, Lock and Assistant read them as
// Motion.springs.<name>.
//   a spring: { stiffness, dampingRatio }   higher stiffness = faster; damping ratio 1 = no bounce
// One value per line. `// ── name ──` starts a group; the comment right above a value says what
// it moves.

const springs = {
    // ── Circles ──
    // A circle swinging out to its place (a little past it, then back), and home again when let go.
    travel:          { stiffness: 300, dampingRatio: 0.58 },
    // A circle following your hand while you drag it.
    held:            { stiffness: 720, dampingRatio: 0.64 },
    // A circle growing in, and swelling when it joins the chain or you point at it.
    pop:             { stiffness: 800, dampingRatio: 0.6 },
    // The jiggle of a drop: landing, a touch, being picked up and let go.
    wobble:          { stiffness: 300, dampingRatio: 0.2 },

    // ── Lock ──
    // A password drop sliding along the row.
    lockSlide:       { stiffness: 115, dampingRatio: 0.5 },
    // A password drop swelling in as you type.
    lockGrow:        { stiffness: 420, dampingRatio: 0.55 },
    // The mascot riding along at the end of the drops.
    keeper:          { stiffness: 260, dampingRatio: 0.6 },

    // ── Assistant ──
    // The drop following your pull out of the top edge.
    assistantDrop:   { stiffness: 210, dampingRatio: 0.7 },
    // The drop settling into place as the bar opens.
    assistantRise:   { stiffness: 260, dampingRatio: 0.62 },
    // The drop going back up into the edge.
    assistantReturn: { stiffness: 420, dampingRatio: 0.8 },
    // The drop spreading into the bar, and back.
    assistantSpread: { stiffness: 420, dampingRatio: 0.55 },
    // The answer card unfolding under the bar.
    assistantCard:   { stiffness: 380, dampingRatio: 0.62 },
};
