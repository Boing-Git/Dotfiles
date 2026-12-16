# Applying the languages to a corner-dial shell (Quickshell / QML)

Read this when the project is a dial-based desktop shell built from `primitive/` parts (DialDelegate, DialRing, DialRotation, SpringValue, ShapeMorph, SymbolIcon, SmoothText) with M3E tokens in `variables.js` and colour roles from a wallpaper-generated `Colors` singleton. It maps the brand tricks onto those parts.

## The shell's native language is M3E

Springs from `Vars.springs.*`, shapes from `M3Shapes`, colour roles from `Colors.*`, surface steps for rings. So the default advice is: **go deeper into M3E, borrow Apple's discipline for continuity and concentricity, borrow Nothing's discipline for reduction on OSDs.**

## Where each pillar lives

| Pillar | Where to look | Typical premium move |
|---|---|---|
| Continuity | `DialDelegate` open/close (grow spring, content opacity), `DialRotation` snap/glide, OSD hand-over (`Dials.popUpAt` → `openFrom`) | Content fades over a continuing container; springs keep velocity; the element you dragged lands with the gesture's velocity (`SpringValue.velocity`) |
| Hierarchy | `Colors.primary` for the selected tile/pill only; `surface_container*` steps for bands and rings; `ControlCenterSettings` sizes | Selected grows *and* morphs; siblings are containers; empty slots are outline-variant dots |
| Restraint | OSDs (volume, brightness, workspaces): one number, one icon, one ring | Remove anything on an OSD that isn't the level; keep one gem shape per OSD |
| Finish | Rotated items (`rotation: -(ringDeg + 90)`), flipped content on top spots, `antialiasing`, `layer.samples` | Keep pictures and text upright on every spot; digits inside a shape's inner circle (padding ≈ 25% of the shape) |
| Response | `KnobRing` rubber band + shake, `DialDelegate` state layers, tick sound in `DialRotation` | Rubber band with a small cap so turning back is instant; one shake per limit hit; ticks rate-limited |

## Concrete patterns that already exist (reuse, don't reinvent)

- **Shape morph on state change**: `ShapeMorph { shape: selected ? "6SidedCookie" : "4SidedCookie" }` (spring from `Vars.springs.expressive.default.spatial`).
- **Spring any number**: `SpringValue { to: target; stiffness; dampingRatio; epsilon }` and read `.value`; set `.velocity` before changing `to` to hand a gesture's speed over.
- **Effects curve**: `Behavior on opacity/color { NumberAnimation/ColorAnimation { duration: Vars.expressiveFastEffects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.expressiveFastEffects.bezier } }`.
- **Hand-over in the same spot**: `Dials.popUpAt(name)` returns the size to continue from; `dial.openFrom(size)` crossfades content.
- **Drag affordances**: `ArrangeLayer` (lifted ghost with tilt from velocity, spots popping in staggered, target "inhale" via `ControlTile.dropHot`), `DevicePill` / `ControlTile` wiggle in Edit.
- **Upright on all 8 spots**: compute from `dial.midDeg` / `sweepDeg`; never assume a quarter circle.

## Review prompts for this shell

- Does every open/close go *from* and *to* the hot corner (or hand over in place)? Any OSD or dial that pops at full size is a continuity miss.
- Are all spatial motions springs from `Vars.springs`, and all colour/opacity motions `expressiveFastEffects`? Grep for `duration:` with other values.
- Does anything move that the user didn't change? (Date badge, clock, rings re-laying out on open.)
- On each of the 8 spots: is text upright, are pictures upright, does nothing clip? Test top-left, top, right, bottom at least.
- Are the selected item's three cues (size, shape, primary colour) present on every ring?
- Is every drag gesture taught once (wiggle / hint / reward) and reachable without the gesture?
- Sound: does a fast spin rattle pleasantly and a slow one tick once per item? Is hover silent?
- Does the control center's volume knob and the volume OSD agree instantly after fast up/down? (Follow logic should compare against where the knob is *heading*, hold off chasing echoes while the user turns, and resync on settle.)

## The shell's grammar (for original ideas)

Use with `original-ideas.md`. Re-read the code before relying on this; the shell moves fast and this list is a starting point, not the truth.

**Signature sentence** (from its own onboarding): "This isn't a bar or an island. Your tools are dials that live in the corners and on the edges of the screen."

**Nouns**
- **Spot**: one of 8 places (4 corners = quarter circles, 4 edge middles = half circles). `Dials.spots`.
- **Dial**: a disc that grows out of its spot (`DialDelegate`). Homes hold a spot (`Dials.homes`); OSDs visit one and share it (`Dials.popups`).
- **Ring**: items on an arc that turn past a fixed selection mark (`DialRing` + `DialRotation`), on a **band** (`DialBand`).
- **Tile**: an M3 cookie shape on the outer ring (a control, an app, a wallpaper). **Pill**: what is inside the selected tile, on the inner ring (`DevicePill`).
- **Knob**: a tick ring whose angle is a value (`KnobRing`). **Timeline**: a wavy ring you scrub, with a **gem** at the mark (`TimelineRing`).
- **Corner card**, **date badge**, **clock**: what sits at the dial's centre.
- **Ghost** and **drop spot**: a thing pulled off its ring and the places it can land (`ArrangeLayer`).

**Verbs**: peek · grow · turn · throw (fling) · snap · tick · morph · hand over (one dial carries on from another's size) · pull off · drop on · swap · flick away · rubber-band · shake · wiggle (Edit).

**Laws**
1. Everything comes out of an edge or corner and goes back into it. Nothing floats in the middle of the screen.
2. Selection is a fixed angle; the content turns to it. The hand turns things, it does not point at them.
3. Radius is depth: outer ring = what, inner ring = which, the centre = now (date, clock, card).
4. Angle is value (knobs, timeline).
5. Selected = bigger + another shape + primary colour, together.
6. A value has one home and may visit (the volume knob lives in the control center; the OSD is the same value visiting a spot).
7. No rectangles, no lists, no bars. A list is a ring; a panel is a dial; a slider is a knob.
8. Content works on every spot (`startDeg` / `sweepDeg` / `midDeg`), so any idea must work on a quarter and on a half circle.

**Open seams worth checking** (verify each is still open)
- Verb gaps: *pull off* exists for device pills and the Screenshot pill only; *flick away* for pills only; *hand over* for OSDs only; *throw* means "scroll further" everywhere and nothing else.
- Unused inputs: throw speed beyond gliding, the pointer's distance from the centre (`hoverRadius`), dwell on a peeked corner.
- Unused states: the closed dial (a 20 px corner that says nothing), the peek (56 px, shows where but not what), an empty ring.
- Unused places: spots with no home dial; the gap between rings when a control has no timeline.
- Two at once: two dials are never open together; nothing can be carried from one dial to another except device pills onto Media.
- Generic leftovers: whatever the user still gets from another program (notifications, clipboard, calendar, window switching).

## Longevity watch-list for this shell

Use with `staying-one-with-the-user.md`. These are the places wear is most likely here; confirm each in the code before reporting it.

- **Wait tax**: `DialDelegate` shows content only when the dial reaches full size, and a press only counts once the content shows. Does typing during the grow reach the search?
- **Muscle memory**: what decides a ring's order and where it starts on open? Are tile shapes assigned by index (they shift when the list changes) or by identity?
- **Novelty decay**: the expressive spring and the tick play on every open and every notch. Frequent actions want the standard spring; ticks want to thin out at speed and go quiet in context.
- **Accidental activation**: 8 spots is most of the screen's edge targets. What does a hot corner do under a fullscreen window or during a drag from an app?
- **State loss**: `closeOnExit` + `leaveGraceTime`; what a reopen restores; a `variables.js` save reloads the whole shell.
- **Forgotten gestures**: `Vars.hintTimes` (0 = hints off), and whether the tour can be replayed from inside the shell or only by IPC.
- **Crowding**: 4 homes on 8 spots; how many tiles fit in a 90° sweep before scrolling; each new dial vs. a new control inside the control center.
- **Tuning friction**: feel settings (momentum, flick, tick volume, springs) live in `variables.js` only.
- **Context**: one `PanelWindow` per dial with no per-screen `Variants`, so check what a second monitor gets.
- **Trust**: knob vs. OSD agreement; slow DDC brightness; errors on pills.
- **Maintenance drag**: the size of `ControlCenter.qml`; per-spot maths (date badge, clock) that every new centre element has to repeat; `qs ipc call dials move <name> <spot>` is the existing way to see a dial on every spot.
- **Who builds it**: the project's CLAUDE.md may say the look is the user's to build and the logic is the assistant's. Mark each fix as logic or look.
