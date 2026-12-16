# Bug hunting in games: UI, input, state, timing, audio, offline

A critique asks "is this good?"; a bug hunt asks "where does this break?". Bugs matter to UX because players can't tell a bug from a design decision: a setting that is missing on desktop reads as "this game has no mute", a late sound reads as lag, a results screen covered by confetti reads as "I couldn't see my time". This file is a method plus a catalogue of bug classes, each with the smell to look for in code and the check that proves it.

## Contents
1. Method
2. Bug classes (smell → check → typical fix)
3. Proving it: a headless test harness
4. Reporting format
5. Self-check before you report

---

## 1. Method

1. **List the journeys**, not the files: first launch → first input → first move → pickup → locked door → win → results → next level → pause → settings → leave the app and return → offline → reload. Each journey crosses several modules; most bugs live at the crossings.
2. **Build the state matrix** for the journey under test: platform (desktop / phone / tablet / app wrapper) × input (mouse, touch, keyboard, gamepad) × mode × each setting that changes behaviour (sound off, reduced motion, dark theme, larger text) × lifecycle (first run, returning, hidden and shown, offline). You can't test every cell; pick the ones the code treats differently (search for the branches).
3. **Read the code along the path** with the catalogue below open. Look for the smells; each match is a hypothesis.
4. **Reproduce in the running game** whenever possible (a real browser, real input events, phone and desktop sizes). A bug you reproduced is Observed; one you only read is Inferred. Say which.
5. **Fix at the cause**, smallest change that fully solves it, and add the check that proves it (a test step, an assertion, a screenshot).
6. **Re-run the whole journey** after fixing: fixes that touch shared state (settings, timers, audio) often break a neighbour.

## 2. Bug classes (smell → check → typical fix)

### A. State and ordering
- **Read after overwrite.** "Remember where the player came from" saved *after* the variable was set to the new value, so it always saves the new one. Smell: `x = next; … if (x !== next) save(x)`. Check: toggle into the mode and back; do you return where you were?
- **Flags not reset** on restart / new level / undo / replay: a per-run counter, a lock, a cooldown, a "seen" flag. Check: do the same action twice in a row, and after an undo.
- **Timers outliving their screen.** `setTimeout` that updates a dialog after it closed or after a new run started. Check: close the screen mid-animation, start the next run fast. Fix: check `dialog.open` or a run token in the callback; clear timers on close.
- **Listeners added repeatedly.** A function called on every win that adds a `close` listener without `{ once: true }`, or a handler re-bound on every settings render. Smell: `addEventListener` inside a function that runs more than once.
- **Snapshot/restore that misses a field.** Undo restores position but not the timer offset, the lock, a power-up clock. Check: every field mutated during a run appears in the snapshot.
- **Shared default objects.** `settings = { ...DEFAULTS }` shares nested objects; mutating `settings.x.y` changes the defaults. Fix: replace nested objects instead of mutating them.

### B. Settings and persistence
- **Setting invisible on a platform.** A control placed inside a section gated by CSS (`.only-touch`, `.only-phone`, media queries). Check: open Settings at desktop, phone and tablet sizes and with and without touch; every setting a player could need is visible.
- **New setting without validation or migration.** Saved JSON from an older version, a renamed value, a corrupted store. Fix: validate every key against its allowed values on load; version the format.
- **Saved but not shown / shown but not saved.** UI sync missing for a new key, or the change handler not saving. Check: change, reload, look.
- **Not applied live.** Volume, theme or controls that only apply after a restart.
- **Storage throws** (private mode, quota): wrap every access; the game must run with storage disabled.

### C. Input
- **Pointer types:** touch vs mouse vs pen; swipe logic that only works with one. `pointercancel` and `lostpointercapture` must end drags. Multi-touch: second finger.
- **User activation:** touch `pointerdown` does not grant activation (audio, fullscreen, vibration need `pointerup`/`touchend`/`click`/`keydown`).
- **Keyboard:** key repeat (`e.repeat`), keys held when the window loses focus (clear on `blur`), Space/Enter inside a focused button or input, `e.code` vs `e.key` on non-QWERTY layouts, IME composition.
- **Gestures stolen by the browser:** scroll, pull-to-refresh, double-tap zoom, long-press menu (`touch-action: none`, `contextmenu` prevented on the play surface).
- **Accidental skips:** a held key or mashed tap dismissing a results screen; guard for 300–500 ms after it opens.
- **Continuation:** a gesture that should keep going (hold to repeat, drag on after a stop) silently ending.

### D. Timing and lifecycle
- **Frame-rate dependence:** movement or physics per frame instead of per second (`dt`); clamp `dt` after a hitch.
- **Hidden tab:** `requestAnimationFrame` stops, timers throttle to ≥ 1 s; clocks must pause and shift every running timer by the paused time (power-up timers, cooldowns, animations that use start times).
- **Clocks:** `Date.now()` jumps with system time; use `performance.now()` for durations. Daily content keyed by local date vs UTC: decide, and handle the day boundary while playing.
- **Async races:** a slow response for screen A arriving after the player switched to screen B (use a request id and ignore stale answers); double submits; token refresh running twice.

### E. UI and layout
- **Narrow screens:** test at 320–400 px; long words, long translated strings, and grids that don't wrap cause sideways scrolling. Check `scrollWidth > clientWidth` on scroll containers.
- **The `hidden` attribute losing to CSS** (`.x { display: grid }` beats the UA `[hidden]` rule): add `[hidden] { display: none !important; }`.
- **Stacking:** toasts, popovers or effects behind a modal dialog (top layer), or effects drawn over essential UI (confetti over the score, particles over the timer). Check screenshots mid-animation.
- **Focus:** where focus goes when a dialog opens and closes; focus visible on every control; no keyboard traps.
- **Safe areas and viewport units:** notches, home indicators, `100vh` on mobile browsers (use `dvh`/`svh` or JS).
- **Dark mode and themes:** contrast of every state in every theme; colours read before the theme applied.
- **Reduced motion:** every animation path honours it, including canvas effects and celebrations.

### F. Audio
See `audio.md` section 6 for the full catalogue. The usual suspects: no sound until a gesture, late sounds after silence (device idle), bunching after a suspended clock, music in the background, volume pumping from a limiter, sound settings hidden on a platform, "off" not honoured by every path, buzzing from fast repeats.

### G. Rendering (canvas / WebGL)
- **Device pixel ratio** changes when a window moves between monitors; canvas size 0 when hidden; resize loops with ResizeObserver.
- **Fonts:** text or icon glyphs drawn before the font loads (check `document.fonts`).
- **Growing arrays:** effect lists, particle pools or "live" lists that are pushed every event and never pruned.
- **Per-frame allocation** of paths, gradients and arrays in hot loops on low-end phones.

### H. Offline, PWA and app wrappers
- **Stale files:** a service worker serving an old `game.js` with a new `index.html`; cache versions not bumped; update reload loops.
- **`file://` and app wrappers** behave differently: no service worker, different storage, user-agent checks.
- **Android WebView:** `onPause` doesn't stop JavaScript or audio; Back must close dialogs first.
- **iOS WKWebView:** silent switch mutes Web Audio; file URLs; no `vibrate`.

### I. Network features (leaderboards, accounts)
- Offline and slow paths show a plain message, never a hang or raw error; double posts are idempotent; old servers missing a column are handled; the player's own row is found.

### J. Data, scores and progression
- Exploits: replays or cheats counting toward bests, XP from repeated quick wins; daily streak math off by one around midnight; best times compared across different conditions.

### K. Accessibility
- Missing labels, `aria-live` regions that spam, colour-only states, sound-only cues, motion that ignores the setting.

## 3. Proving it: a headless test harness

When you can run the game, prove fixes instead of asserting them:
- **Copy the build** to a scratch folder and inject, before any game script: an error collector (`window.__errs`, `error` and `unhandledrejection` listeners). Expose internals through a test hook at the end of the game's closure (`window.__t = { game, settings, audio: () => audio }`) and a log of played sounds. Never ship the hooks.
- **Drive it with real input** (Selenium/WebDriver actions or Playwright), not `element.click()` alone: real events grant user activation, so audio and other gated APIs behave as for a player.
- **Assert on state, not just "no crash":** the mode after toggling back, `audioContext.state` after turning sound off, the sounds logged after a move, the music duck level after a win, `scrollWidth <= clientWidth` at 390 px.
- **Screenshot** desktop and phone sizes at the moments that matter (settings, results mid-celebration), and look at them.
- **Re-run after every fix**; the harness is cheap once written.

## 4. Reporting format

```
## Bugs found
| # | Sev | Area | Symptom (player's words) | Repro | Cause (file:line) | Evidence |
|---|-----|------|--------------------------|-------|-------------------|----------|
| 1 | 3 | Settings | "There's no way to turn the music off on PC" | Desktop, open Settings | sound toggles inside .only-touch section, index.html:445 | Observed (screenshot) |

## Fixes
1. **[symptom]**: what changed (file:line), why it fixes the cause, how it was verified (test step / screenshot), and what it could affect.

## Not fixed / needs a device
What couldn't be reproduced here (iOS silent switch, Bluetooth latency, a specific Android WebView) and the exact steps to check it on the device.
```
Severity uses the scale in SKILL.md (4 Blocker … 1 Polish). Rank by severity, then by how many players hit it.

## 5. Self-check before you report

- Did I reproduce it, or only read it? Label honestly.
- Is the fix at the cause, or does it hide the symptom (a longer timeout, a try/catch that swallows)?
- Did I re-run the neighbouring journeys (settings change during a run, pause during a celebration, hide the tab during music)?
- Did I check the platform I can't run (say what to test on it) instead of assuming it works?
- Did I avoid scope creep: every change traces to a bug or a requested feature?
