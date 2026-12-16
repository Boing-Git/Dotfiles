# Premium signals: the audit checklist

Work through it in this order. Frictions first, because one jump undoes ten flourishes.

## 1. Physical continuity (motion)

- [ ] **No teleports.** Nothing appears, disappears, resizes or recolours in one frame unless it's < 2 px. Watch especially: content that "pops in" when a container finishes growing, lists that swap, icons that change.
- [ ] **One motion vocabulary.** Spatial changes use one spring family (or one curve family); effects use one short non-bouncy curve. Mixed durations (300 here, 421 there, 476 elsewhere) on things that move together read as cheap.
- [ ] **Interruptible.** Changing the target mid-motion keeps velocity (springs do; fixed-duration curves restart and "catch").
- [ ] **Follows the hand.** While pressed, the thing tracks the pointer 1:1 (no easing). On release, the gesture's velocity is handed to the settle (fling), and limits rubber-band rather than stop dead.
- [ ] **Spatial transitions.** What you clicked is what opens; close returns to it. Hand-overs between two things in the same place carry size and position across (crossfade the content, continue the container).
- [ ] **Motion budget.** One hero property per interaction; the rest are effects.
- [ ] **Frame budget.** No dropped frames during the hero motion (avoid blur/layer effects on many items; cache textures; keep JS per frame tiny).
- [ ] **Reduced motion** path exists (fade/crossfade).

## 2. Hierarchy

- [ ] One primary action per surface, and it is the biggest/boldest/primary-coloured thing.
- [ ] Colour comes from roles (primary/container/surface steps), not hand-picked hex. Test at three hues.
- [ ] Containment instead of lines: group with a surface step up, not a divider.
- [ ] Type uses discrete levels (title / body / label) with real jumps in size and weight.
- [ ] The current state is visible without hovering (selected, on/off, loading, error, disabled).
- [ ] Empty, loading and error states are designed, not default.

## 3. Restraint

- [ ] Count colours on the surface. Primary, one or two containers, surface steps, outline, and an error/accent: that's it.
- [ ] **60:30:10 by area.** Screenshot the surface in its common state and measure: `magick shot.png -resize 25% -colors 8 -format "%c\n" histogram:info: | sort -rn` lists each colour with its pixel count. Map each to its role (surface steps, containers, primary/accent) and sum. Aim for about 60 / 30 / 10; flag the accent above ~15% (it stops meaning "this one") and containers above ~40% (no calm base to rest the eye). Measure each state that changes the balance (a picked item, an open dial, light and dark): the accent's share should rise with intent, never by default.
- [ ] Count shapes: one family for interactive items, one for status/badges.
- [ ] Every decorative element answers "what does this tell the user?" If nothing, remove it.
- [ ] Text: labels short, no redundant units, no two labels saying the same thing.

## 4. Finish

- [ ] Hairlines and borders land on whole pixels; curves are antialiased (no jaggies on rotated items).
- [ ] Radii are consistent and, where nested, concentric (inner = outer − inset).
- [ ] Optical alignment: icons centred by their visual mass, text baseline-aligned with icons, digits inside a shape's inner circle.
- [ ] Nothing clips at edges, including rotated/flipped content on other screen positions (corners, edges, top vs bottom).
- [ ] Consistent icon weight (filled vs outlined used as a state, not at random).
- [ ] Dark and light both checked; translucency legible over a busy wallpaper.

## 5. Response

- [ ] Hover and pressed states on every interactive thing (state layers, ~8–12%).
- [ ] Feedback within one frame of press, not on release.
- [ ] Detents feel like detents (a tick, a small pop), limits feel like limits (rubber band, a shake once, not repeatedly).
- [ ] Sound: one timbre family, sized to the event, rate-limited; hover is silent.
- [ ] Async actions show progress where the action happened (on the tile, not elsewhere) and never block the UI.
- [ ] Keyboard: everything mouse-reachable is key-reachable; focus never gets lost; Backspace/Esc/Enter do the expected thing in every mode.

## 6. Wiring and coverage (the laws in SKILL.md)

- [ ] **Control map.** A table of every control → what it changes. No thing has two controls; no control has two effects. Duplicates collapse into the control where the value is shown.
- [ ] **Signifiers.** Every tappable thing has hover, pressed and focus states and an icon or label saying what it does; nothing inert looks tappable.
- [ ] **Interruptions.** Messages, tips, prompts and rewards wait for a natural break; nothing pops up mid-task or in the gap before a result appears.
- [ ] **Focus.** After a pointer tap on any secondary control, the main input still takes keys.
- [ ] **Theme coverage.** Every colour comes from a role that follows both the system scheme and an explicit Light/Dark choice. Hard-coded colours inside only a `prefers-color-scheme` query ignore the explicit choice.
- [ ] **Family.** Sibling pages use the product's type roles, wordmark, themes and motion, not generic defaults.

## Teaching gestures (discoverability)

Hidden gestures (drag, fling, long-press, pull-off) feel premium only once the user knows them. The pattern all three brands use:

1. **Affordance at first contact.** The thing that can be dragged shows it the first time it is touched or the first time its mode is entered: a wiggle (Apple's home-screen jiggle, M3's Edit wiggle), a lift (shadow/scale on press), a peek in the direction of the gesture.
2. **Just-in-time hint, once.** A short line near the object ("Pull out to drop on Media · Flick away to dismiss") the first one or two times, then never again. Remember that it was seen (a tiny state file). Never a tour.
3. **Reward the first success.** A slightly bigger spring, a tick, the target "inhaling". Confirms "yes, that's a thing".
4. **Keep a visible path too.** Every gesture triggers a visible control (a menu item, a button), so power is optional. The gesture is a second way to reach that one control, not a second control (see the control law in SKILL.md).
5. **A place to re-learn.** An "Edit"/help pill or a `?` that replays the hints on demand.

Judge an onboarding by whether a switcher from another shell can do the three most valuable gestures within the first session without reading docs.

## Writing a finding

```
**Continuity** · The clock digits jump when the minute changes
Evidence: ClockFace.qml:61 sets `shown = current` with no motion.
Google: new content drops in on the fast spatial spring while the container morphs (M3E "shape morph + content transition").
Change: SpringValue on verticalCenterOffset from −10 → 0, opacity 0.2 → 1 over the same spring; morph the shape to the next in the list on each change.
Tweak: 10 px drop for subtle, 16 for playful; keep opacity on the effects curve.
```
