---
name: m3e-ui
description: Builds Material 3 Expressive (M3E) UI correctly, with Google's real numbers instead of a look-alike. Covers M3E's colour roles, the shape scale and the 35-shape library, type scale, state layers, the spring motion scheme, and exact component specs (buttons and their shape morph, icon buttons, button groups, split button, FAB and FAB menu, toolbars, the slider at every size including the thin seekbar, wavy and linear progress, loading indicator, switch, search bar and search app bar, lists, carousel, menus, dialogs, navigation). Use it whenever the user asks for M3E, M3, Material You, Material 3 Expressive, "expressive", a Google / Pixel / Android 16 look, or names an M3E component (slider, wavy progress, loading indicator, button group, connected buttons, split button, FAB menu, floating toolbar, carousel, search bar, cookie shape), and whenever building or fixing any UI in a project that already follows M3E (Quickshell / QML shells, web, GTK), even if the user only says "make it M3E" or "it doesn't look like M3E".
---

# M3E UI: recreate Material 3 Expressive exactly

M3E fails to read as M3E for three reasons, nearly always: **wrong numbers** (a 6 px track where M3E has 16, a 12 px radius where the token is 16), **wrong roles** (primary used as decoration, a track in grey instead of secondary container), and **wrong motion** (a 300 ms ease where M3E has a spring). This skill fixes all three by working from the tokens, never from memory of how a screenshot looked.

## How to work

1. **Find the source of truth before drawing anything.** In this order:
   - A design-language package in the project. In the user's dotfiles: `quickshell/Design language/` (an M3E implementation whose tokens are copied from androidx.compose.material3 at a pinned revision): `src/tokens/defaults/<component>.ts` holds each component's numbers, `motion.ts` the springs, `shape.ts` the corners, `state.ts` the state-layer opacities, `typography.ts` the type scale. `docs/components/<Component>.md` says how each is used, `docs/WEB_DEVIATIONS.md` what had to change for the web. `site/` is a working M3E site (its sticky app bar and search are the reference for pinned bars).
   - The project's own primitives that already implement a piece (Puffy: `puffy/core/primitives/`: SlimBar, Slider, LoadingIndicator, ToggleSwitch, SearchBar, GroupedListItem, M3Shapes / m3shapes.js; shared: `shared/SpringValue.qml`, `shared/m3shapes.js`). Extend these, never fork a copy (ux-expert law 7).
   - The **m3e MCP server** (`mcp__m3e__*`, the `@m3e/mcp` catalog of the M3E web components, installed in `~/.local/share/m3e-mcp`), for any component's anatomy, slots, states and token names: `search_components` / `list_components` to find it, `get_component` for its parts and remarks, `list_css_properties` (with `component`) for every token it has (heights, paddings, shapes, colours), `get_usage_example` for how it's put together. It gives token *names*, rarely values: the default values are in `~/.local/share/m3e-mcp/node_modules/@m3e/web/dist` (grep the token, e.g. `list-item-one-line-height, 56px`). It's a web implementation, so where it and androidx disagree on a number, androidx (the package above) wins. If the tools aren't loaded in this session, talk to it over stdio: `node ~/.local/share/m3e-mcp/node_modules/@m3e/mcp/dist/cli.js` (JSON-RPC: `initialize`, then `tools/call`).
   - `references/tokens.md` and `references/components.md` here, for what the package lacks (slider, search, lists, carousel, menus, chips…).
2. **Name the component and its size** (XS / S / M / L / XL) before writing. Every M3E component has fixed sizes; "about this big" is how a look-alike starts.
3. **Pick roles, not colours** (`references/tokens.md`, Colour). Check 60:30:10 on the result: surface ~60%, containers ~30%, primary ~10%.
4. **Pick the motion from the scheme** (`references/tokens.md`, Motion): spatial vs effects, fast / default / slow, expressive vs standard. On screen and moving: the critically damped feel; entering or exiting: the fast spatial spring (ux-expert law 8).
5. **Build it, then check it against the spec, number by number**, on a screenshot at 1:1: track thickness, handle size, gaps, corner radii, the stop dot, padding. Write the checked numbers in a comment at the top of the component (what M3E says, and any deliberate deviation and why).

## The M3E signatures (what makes it read as M3E at a glance)

- **Shape morph on press**: buttons go from round to a smaller corner while pressed (S button 20 → 8 px), and selected toggle buttons change shape (round ↔ square). Shape carries state.
- **Gaps instead of borders**: slider handles stand in a gap cut out of the track; connected button groups and segmented lists are separated by 2 px gaps with small inner corners (≈ 4 px for lists, 8 px for buttons) and full outer corners.
- **Tonal containers**: surfaces step through surface_container_lowest … highest; no drop shadows for hierarchy, no outlines where a tone step does it.
- **Springs**: spatial motion overshoots a little (expressive damping 0.6–0.8), effects (colour, opacity) never do (damping 1).
- **The shape library**: cookie (4–12 sided), clover, sunny, pill, gem, burst… used for avatars, album art, the loading indicator, and emphasis, from `m3shapes.js` (never hand-drawn polygons).
- **Wavy progress**: a 4 px stroke that waves (amplitude ≈ 3 px, wavelength 40 px determinate / 20 px indeterminate) while active, flattening when paused or reduced-motion.
- **Stop indicators**: a 4 px dot at the end of a slider's or progress track's inactive part, in primary.
- **Emphasized type**: a heavier weight of the same style for the one thing that matters (title medium → bold).

## Pitfalls (each one seen in real attempts)

- A slider drawn as a thin line with a round thumb: that is M2 / pre-M3E. M3E's handle is a **4 px bar** (2 px while dragged), taller than the track, with a **gap** either side, the active track in primary and the inactive in **secondary_container**, plus the stop dot.
- The "thin" media seekbar is not the XS slider: it is the wavy-progress geometry (4 px stroke) with the slider's bar handle and gaps. Use the same thickness for the wavy and the straight part.
- Track ends: the outer ends of a slider track are fully round (or the size's corner token), the ends next to the handle are **2 px**.
- Search bar: 56 px tall, fully round, surface_container_high, leading search icon, the hint in on_surface_variant. Pinned (sticky) at the top of what it searches, on its own surface; the content scrolls under it and a hairline or tone change shows when something is under it.
- Pressed state: 10% (not 12%) of the content colour over the container; hover 8%, focus 10%, dragged 16%; disabled content 38%, disabled container 12%.
- Never animate colour with an overshooting spring, never animate position with a linear curve.
- One primary per view. A screen of primary tiles has no accent left.
- List items: one line 56 px, two 72, three 88, the words centred on the trailing control (a switch beside a top-aligned label reads as unrelated). A control that sits under its label (a slider, a button group) goes 8 px under it, not a row's height away.
- Concentric corners: an element inset by p inside a container of radius R gets radius R − p (not the same R).

## QML (Quickshell) recipes

`references/qml-recipes.md`: springs in QML (SpringValue vs Behavior + bezier fallbacks), cutting the handle gap, the wavy line with PathPolyline, shapes from `m3shapes.js` with an image fill, the shape-morph button, the segmented list, the sticky search bar, and the traps of Qt 6.12 (MultiEffect masks crash: fill a Shape with an Image instead).
