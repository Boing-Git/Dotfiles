# Problem → solution catalogue

Common game UX problems, each with proven fixes, their trade-offs, and how to verify. Adapt them to the game's identity and audience; don't paste them. Every entry gives at least two options so you can pick one that fits.

## Contents
1. First minute and onboarding
2. Feedback and game feel
3. HUD and information
4. Locks, rules and "why can't I…?"
5. Failure, retry and results
6. Motivation and progression
7. Menus, settings and navigation
8. Touch, controls and input
9. Accessibility
10. Performance-related UX
11. Sound and music

---

## 1. First minute and onboarding

**Players don't know what to do in the first 10 seconds**
- Fix A: make the level teach. Place the first goal or threat so the only sensible action is the one you want learned (Super Mario Bros. 1-1).
- Fix B: an idle nudge. After ~3 s without input, show an in-world hint (pulsing arrows, a ghost hand) pointing at the possible actions; hide it on the first input.
- Fix C: one short line of instruction naming only the input the player is using ("Swipe to move"), shown in context rather than on a menu screen.
- Trade-off: A costs level-design time; B adds a visual that veterans see if they pause at the start; C is still text.
- Verify: first-input time in playtests (aim under 5 s); share of new players who complete the first goal.

**Tutorial is a wall of text**
- Fix A: cut every card to one sentence; move the rest into contextual hints shown when the player first meets the thing.
- Fix B: replace text with a demonstration (a short loop of the action) or a guided first attempt.
- Trade-off: less text means some players miss details; mitigate with a re-openable help or glossary.
- Verify: read-time vs. card length; repeat mistakes on the taught mechanic.

**Too many systems introduced at once**
- Fix A: sequence: one mechanic per level or room, practised several times before the next (Portal).
- Fix B: lock secondary UI (shops, upgrades, settings beyond basics) until the core is understood.
- Trade-off: slower access for experienced players; give them a skip.
- Verify: completion rate of each early step; where players stall.

**Veterans are forced through the beginner script**
- Fix: make tutorials skippable or speedable; detect competence (e.g. they already used the mechanic) and skip the lesson.
- Trade-off: some skippers then miss something; keep a reminder available.
- Verify: skip rate and the success rate of skippers afterwards.

## 2. Feedback and game feel

**An action has no feedback, or it's delayed**
- Fix A: respond within ~100 ms with both visual and audio feedback, then play longer animations after.
- Fix B: add a press state (scale ~0.95, colour change) plus a short sound to every interactive element.
- Trade-off: more assets; sound must be tuned to avoid fatigue.
- Verify: input-to-response timing in a frame capture; playtest comments like "did that work?".

**The game feels flat or lifeless**
- Fix A: a juice pass (see `game-feel.md`): easing on all movement, squash on impacts, particles on pickups, rising pitch on streaks.
- Fix B: focus juice on the single most frequent action first; it gives the biggest return.
- Trade-off: too much juice obscures the playfield; respect reduced motion.
- Verify: A/B playtest preference; whether the playfield stays readable.

**Important events get the same feedback as trivial ones**
- Fix: scale feedback by importance (size, duration, sound layers); reserve screen shake, flashes and fanfares for big moments.
- Trade-off: needs a clear ranking of events.
- Verify: ask players which moments felt big; compare to the intended ranking.

## 3. HUD and information

**Key info is far from where players look**
- Fix A: move temporary, urgent info into the eye-line (near the character or action), e.g. floating labels at the event location.
- Fix B: keep the HUD item where it is, but animate it on change (pulse, colour, count) so it pulls the eye at the right moment.
- Trade-off: A clutters the play area if overused; B only works if the change is noticeable.
- Verify: eye-tracking or "what was your time?" questions in a playtest.

**HUD is cluttered**
- Fix A: subtract. For each element ask "does the player need this *this second*?"; hide the rest until relevant (contextual HUD).
- Fix B: move location info into spatial UI (markers on objects) and status into meta effects (vignette, sound).
- Fix C: offer HUD modes (full / minimal), like Breath of the Wild's Normal / Pro.
- Trade-off: hidden info can be missed; make it summonable.
- Verify: count of HUD elements visible during core play; players' ability to answer key-state questions.

**Text is hard to read over the game**
- Fix: a backing plate, outline or shadow; at least 4.5:1 contrast for small text (WCAG AA); test on the brightest and darkest scenes.
- Trade-off: plates cover more of the scene.
- Verify: contrast checker on real screenshots.

**Numbers jitter as they change**
- Fix: tabular (monospaced) digits; fixed-width containers.
- Verify: watch the timer tick.

## 4. Locks, rules and "why can't I…?"

**Players hit a blocked action and don't know why (locked door or exit, disabled button)**
- Fix A: a visible signifier *before* contact (padlock icon, barred door), not just a colour change.
- Fix B: on contact, a large, close-to-the-action explanation that names the unlock condition ("Find the lantern first"), with feedback (shake, dull sound).
- Fix C: when the condition is met, a clear unlock moment (sound, burst, the signifier changing), ideally visible from where the player is.
- Trade-off: icons add visual noise; big callouts interrupt, so keep them dismissible and short-lived.
- Verify: playtest: do players understand the lock before touching it? Time from first contact to meeting the condition.

**A rule is never explained (hidden mechanic)**
- Fix A: surface it at the moment it matters (a tooltip or callout the first time).
- Fix B: make it visible in the world (telegraph it, like Into the Breach's attack previews).
- Trade-off: B may constrain the design (Subset cut mechanics they couldn't make clear).
- Verify: ask players to explain the rule after play.

## 5. Failure, retry and results

**Retrying takes too long**
- Fix A: one-tap retry on the fail screen and on the main play screen, under 2 s from death to playing.
- Fix B: auto-restart, with a short skippable recap.
- Trade-off: easier to retry without reflecting; show one learning point on the fail screen.
- Verify: time from failure to the next input; retry rate after the first failure.

**Wins don't feel like wins; losses feel like nothing**
- Fix A: a proportional results ceremony: count-up, sequential reveals with rising pitch, a distinct "new best" moment.
- Fix B: reframe losses against the player's own past ("+2.2 s from your best", Overwatch-style career comparisons).
- Fix C: show the next goal (next star, next unlock) to open a loop.
- Trade-off: ceremonies slow down repeat players; let a tap skip them.
- Verify: replay rate from the results screen; skip rate of the ceremony.

**Results screen gets skipped by accident**
- Fix: ignore input for ~300–500 ms after it appears; separate menu confirm from in-game action buttons.
- Verify: playtest with button mashing.

## 6. Motivation and progression

**No reason to play again**
- Fix A: mastery goals (stars or medals for efficiency, time, no-hit), each showing what the next one needs.
- Fix B: shared goals (daily seed, leaderboards by the same conditions).
- Fix C: unlockable variety (new modes, cosmetics) shown as locked previews.
- Trade-off: goals can feel like chores; keep them optional.
- Verify: sessions per player; return rate the next day.

**Leaderboards feel unfair**
- Fix A: rank only like-for-like runs (same mode, same size or seed, same assists).
- Fix B: show percentile or personal improvement for players far from the top.
- Trade-off: more boards to maintain; fewer entries per board.
- Verify: share of players who open the leaderboard twice or more.

**Rewards the player doesn't understand**
- Fix: introduce the goal before the reward; say what a reward does before handing it over (Hodent).
- Verify: ask what the reward does.

## 7. Menus, settings and navigation

**Too many steps to the common action**
- Fix A: the main action is the largest, focused-by-default button; common actions at most one level deep.
- Fix B: shortcuts (keys, long-press) for frequent actions, with the shortcut shown in the UI.
- Verify: tap count for the top 5 actions.

**A mode or toggle can't be turned off, or its state isn't clear**
- Fix A: make it a real toggle with a visible on state (filled background, `aria-pressed`), and return the player to where they were when turned off.
- Fix B: put the current mode in a persistent chip with an exit action.
- Verify: ask players which mode they're in and how to leave it.

**Settings are only reachable from one place**
- Fix: the same settings screen from the main menu and from pause; changes apply live (volume preview).
- Verify: can a player change volume mid-game in under 3 taps?

## 8. Touch, controls and input

**Mis-taps on small buttons**
- Fix: hit areas at least 44–48 px (64–80 px for primary actions), 8 px apart; the hit area can be larger than the art.
- Verify: mis-tap rate in playtests; measure the hit areas in the DOM or engine.

**Thumb covers the feedback**
- Fix: show press feedback outside the contact patch (ring, glow, offset indicator).
- Verify: watch from over the player's shoulder.

**Controls feel unresponsive or slippery**
- Fix A: input buffering (accept a direction slightly early) and forgiveness windows.
- Fix B: tune dead zones (~10–15%) and sensitivity; expose them in settings.
- Verify: count failed inputs in a recording.

**Instructions mention the wrong input**
- Fix: track the last-used input and show only its prompts (keys vs. touch vs. gamepad glyphs).
- Verify: switch input mid-session and check every prompt.

## 9. Accessibility

**Information carried by colour only**
- Fix: add a second channel: shape, icon, pattern, label or brightness.
- Verify: colour-blindness simulator; greyscale screenshot test.

**Information carried by sound only**
- Fix: a visual cue for each important sound (captions, directional indicators).
- Verify: play muted.

**Motion causes discomfort**
- Fix: a reduce-motion setting (and honour the OS setting) that disables shake, flashes and camera easing.
- Verify: toggle it and check every effect.

**Difficulty locks people out**
- Fix A: assist options that are discoverable, reversible and free of shame (Celeste).
- Fix B: presets plus fine-grained toggles (The Last of Us Part II).
- Trade-off: competitive fairness; mark assisted runs, or keep them off leaderboards.
- Verify: feedback from players with disabilities; completion rates with assists.

## 10. Performance-related UX

**Hitching or slow screens make UI feel broken**
- Fix A: show feedback instantly and do slow work after; skeleton or placeholder states for loading content.
- Fix B: cap particles and effects on low-end devices; animate only transform and opacity on the web.
- Verify: frame-time capture on the lowest target device.

## 11. Sound and music

Full detail, levels and the bug catalogue are in `audio.md`.

**Sounds are sometimes late**
- Fix A: keep the audio output awake while the game is visible (an inaudible keep-alive signal), suspend everything when hidden, and resume on every input event.
- Fix B: drop any sound whose moment has passed (> ~150 ms) instead of playing it late; schedule on the audio clock, never on timers.
- Trade-off: the keep-alive keeps the audio hardware on while the game is open (small battery cost).
- Verify: log input time vs. scheduled time; slow-motion video of tap and speaker after 10 s of silence.

**The mix gets quieter by itself / music pumps on every sound**
- Fix A: lower source levels so peaks sit near −6 dBFS and use the limiter only as a −1 dB safety with a fast release.
- Fix B: duck the music deliberately (one duck gain, fast attack, slow release) on the events that deserve it, instead of letting a compressor do it on every hit.
- Verify: peak meter during the busiest moment; music level before and after a fanfare.

**Players can't change or mute sound**
- Fix: separate music and effects volume in a Sound section shown on every platform, live changes, a sample on release; per-category toggles for the sounds heard most (footsteps, UI).
- Verify: on desktop and phone, mute the music in under 3 taps.

**The music is fatiguing or wrong for the player's speakers**
- Fix A: more than one style (tempo, harmony, instruments) and a tone option (more bass, more mids, brighter).
- Fix B: keep the default in the mids for phone speakers; music 6–12 dB under effects.
- Verify: 20-minute play test; listen on a phone speaker and on headphones.
