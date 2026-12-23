# Google: Material 3 Expressive (M3E)

Announced May 2025, shipped through Android 16 / Wear OS 6 and the Material 3 libraries. Google calls it their most researched update (46 studies, ~18,000 participants, eye-tracking plus surveys). The research claim: expressive layouts are rated more "energetic, friendly, creative", *and* key actions were found faster (Google quotes up to 4×; treat vendor numbers as directional). The deeper point for us: **expression and usability come from the same five levers: colour, shape, size, motion, containment.** Used well they make hierarchy visible; used badly they are noise.

## What makes it feel premium

1. **Spring physics as the motion model.** Not duration + easing. Every spatial change (position, size, shape) runs on a spring defined by *stiffness* (speed) and *damping ratio* (bounce). Two schemes:
   - **Expressive**: visible overshoot (e.g. fast: stiffness 800, damping 0.6; default: 380 / 0.8; slow: 200 / 0.8)
   - **Standard**: resolves without bounce (e.g. fast 1400 / 0.9; default 700 / 0.9)
   - **Effects** (colour, opacity): damping 1.0, very stiff (3800 / 1600 / 800). Effects never bounce.
   Why it works: a spring keeps its velocity when the target changes, so interrupting a motion or chaining gestures never produces a visible "catch". Premium = no catches.

2. **Shape as a first-class token.** A library of ~35 shapes (cookies, clovers, bursts, pills, gems…) and **shape morphing** between them. Shapes signal state (a circle becomes a cookie when selected), group things (one family per surface) and carry brand. Rule: a few shapes per screen, with meaning; not a zoo.

3. **Colour roles, not colours.** primary / on-primary / primary-container / on-primary-container, secondary, tertiary, surface + surface-container steps (lowest → highest), outline / outline-variant, error. Hierarchy comes from *containment* (a surface one step up) rather than dividers. The selected thing is primary; its siblings are containers; the quiet ones are surface. With Material You the palette is generated from the wallpaper, so the roles must hold at any hue.

4. **Emphasis through size and weight.** The selected item grows (not just recolours); the active FAB is larger; type scales jump between levels (titleMedium vs headline) instead of nudging by 1 px.

5. **State layers.** Every interactive surface has hover (8%), focus (10%), pressed (10–12%) overlays of its on-colour. It is what makes a Google UI feel responsive before any animation runs.

6. **Motion is interruptible and gesture-coupled.** Dragging a notification drags its neighbours; letting go hands the gesture's velocity to the spring. The system behaves like a continuous physical surface.

## Rules of thumb worth stealing

- Position / size / shape → expressive spatial spring. Colour / opacity → fast effects, no bounce.
- Which spatial spring: something already on screen moving → the critically damped one that matches ease-in-out; something entering or exiting → the fast one that matches ease-out (SKILL.md, law 8). Where it enters from and leaves to: its home (law 9).
- One shape family per component type; the selected state morphs within the family.
- Build hierarchy with surface steps and colour roles; remove dividers.
- The thing that *changed* is the thing that moves; everything else stays still.
- Hover/press state layers everywhere, 150 ms, no overshoot.
- Dense or serious surfaces: standard scheme and quiet shapes. Playful surfaces: expressive.
- Reduced motion: springs → fades, morphs → crossfades.

## Pitfalls specific to M3E

- Using cookies/bursts as decoration on non-interactive things: they then stop meaning "selected / active".
- Bouncing colour or opacity.
- Many simultaneous springs with different stiffness on one element (reads as wobble).
- Small text on busy shapes: digits must sit inside the shape's inner circle, not its bounding box (a cookie's scallops eat ~10% of the box).

## Applying to a desktop shell

- Dials, OSDs and launchers are the playful tier: expressive springs, shape morph on selection/state change, bold primary on the selected item.
- Settings-like surfaces (lists, toggles): standard springs, outline-variant separators at most, surface steps for grouping.
- Theme from the wallpaper (matugen or equivalent) and test the UI at three hues (warm, cool, grey) because roles that look fine in blue can collapse in yellow.

Sources: m3.material.io (Motion, Shape, Color roles), design.google "Expressive Material Design: Google research", the Material Shapes library, and the motion tokens in `docs/design-language/src/tokens/defaults/motion.ts` if the project vendors them.
