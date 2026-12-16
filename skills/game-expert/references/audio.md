# Sound, music and audio engineering

Sound is half of game feel and the cheapest large source of emotion, and audio bugs are some of the most damaging bugs a game can ship: a late sound reads as lag, a clipped mix reads as cheap, and a sound that never plays on one platform makes the whole game feel broken there. This file covers design (what to play), mixing (how loud, where in the spectrum), music, options, latency, and a symptom → cause → fix catalogue of audio bugs, with extra depth on Web Audio and mobile web views.

## Contents
1. What every sound must do (design)
2. Mixing: levels, headroom, frequency space
3. Music: adaptive, generative, looping
4. Sound options and accessibility
5. Latency: the budget and where it goes
6. Audio bug catalogue (symptom → cause → fix → verify)
7. Web Audio implementation checklist
8. Testing audio
9. Sources

---

## 1. What every sound must do (design)

**One sound, one meaning.** Each sound answers a question the player has: "did that work?", "what did I just get?", "is that a wall or a locked door?", "how did I do?". Two different events that share a sound are a consistency bug (Hodent's consistency pillar); give the locked door a different sound from the wall even if the action is the same.

**Proportional.** Rank events by importance and make loudness, length, pitch range and layering follow the ranking. Footsteps are tiny (30–60 ms, quiet); a pickup is a short bright chord; a record is a longer arpeggio with more voices. If everything is a fanfare, nothing is.

**Variation against fatigue.** Anything heard more than ~20 times a session needs variation: random pitch ±3–8 %, round-robin between 2–4 variants, alternating stereo position (footsteps left/right), random start offset into noise. Rising pitch on streaks (each consecutive pickup a semitone or two higher, reset after a pause) turns repetition into reward.

**Rate limits.** Fast repeated events (sliding through cells, auto-walk, rapid fire) must not trigger one sound each: cap per-sound rate (one every 50–70 ms), merge into a rolling texture, or play every Nth. A sound every 45 ms is a buzz, not footsteps.

**Anticipation and confirmation.** Long actions get a start cue and an end cue (a latch then a chime for an unlock). Reward reveals play in sequence with rising pitch (stars one at a time), not all at once.

**Space carries information.** Stereo pan by where the event happened (the wall on the left sounds on the left; a landmark coming into view sounds from its side). Keep it subtle (pan ±0.3–0.6) and never make essential information stereo-only (mono players, one earbud).

**Silence is a tool.** Thin the mix in calm moments so big moments land. Duck music under fanfares.

**Sound must never be the only channel** for essential information: every important sound needs a visual equivalent (Game Accessibility Guidelines, basic). Test by playing muted.

## 2. Mixing: levels, headroom, frequency space

**Gain staging.** Sum of everything that can play at once must stay under full scale. Rough budget for a small web or mobile game: individual SFX peaks around −12 to −6 dBFS, music bed 6–12 dB below SFX, master peaks ≤ −1 dBFS. A limiter at −1 dB on the master is a safety net for rare peaks, not a volume knob.

**Limiters and compressors pump.** A compressor with a low threshold, high ratio or slow release, driven by frequent loud SFX, pulls the whole mix (music included) down on every hit, then breathes back up: players report "the volume goes low sometimes" or "the music keeps getting quieter". Fix the levels at the source (lower per-voice gain, fewer simultaneous voices) and keep the limiter threshold near −1 dB with a fast release (50–120 ms). Web Audio's `DynamicsCompressorNode` also applies automatic makeup gain, so its output level changes when you change threshold or ratio; re-check loudness after any change.

**Chords sum.** Six overlapping notes at 0.12 each peak near 0.7 before any bus gain. Scale per-note gain by roughly 1/√(voices) for chords and arpeggios with long tails.

**Frequency space.** Give each category its band so they don't mask each other: UI ticks and pickups bright (1–4 kHz), footsteps mid, impacts low-mid, music pads mid, bass low. Avoid long, loud content above ~5 kHz (fatigue).

**Phone speakers can't play bass.** Most phone speakers roll off below ~200–300 Hz. A bass line at 55 Hz is inaudible on a phone and boomy on headphones. Put musical content in the mids, imply bass with harmonics (2nd and 3rd), and if players ask for "more bass", offer a tone option (low shelf + octave down) rather than making it the default. Always test on the phone's own speaker.

**Ducking.** Dip music 6–10 dB under important cues, with a fast attack (30–80 ms) and slow release (300–800 ms). Apply the dip on the event, not on the next scheduler tick: a duck that arrives a second late misses the fanfare it was for. Use a separate duck gain so it never fights the volume setting, and make sure every duck restores (no stuck ducks after an early return or a closed screen).

## 3. Music: adaptive, generative, looping

**Have music, and make it react.** Layers or brightness that rise with tension (time, danger, nearing the goal), thinning in calm moments, stingers on big moments. Tension that tracks something the player shouldn't know (distance to a hidden exit) leaks information; tie it to the clock instead.

**Fatigue.** Players hear the menu and first-level music the most. Vary harmony and melody, keep it low in the mix, avoid harsh highs, and offer more than one track or style. The 20-minute test: if you would turn it off, players will.

**Generative music (Web Audio).** Schedule on the audio clock, not timers: a JS tick every ~100 ms schedules notes ~0.5 s ahead using `audioContext.currentTime` (Chris Wilson's "A Tale of Two Clocks"). Melodies sound musical as a random walk on a scale (steps of ±1–2 degrees, not random leaps) with strong beats snapped to chord tones. Swing = delay every second subdivision by 8–15 % of a beat.

**Never schedule on a stalled clock.** If the context is suspended (background tab, iOS interruption) `currentTime` stops; a scheduler that keeps adding notes, or "catches up" after resume, plays a burst of every missed note at once. Only schedule while `state === 'running'`, and reset the next-note time to now on resume and on `visibilitychange`.

**Changes should be heard now.** When the player changes style or tone, fade out what's ringing (~100–250 ms) and start a fresh bar, instead of waiting for the current 4-second chord to end.

**Loops.** Recorded loops need sample-accurate loop points (`loopStart`/`loopEnd`), no silence padding at the start of the file (encoders add some: trim it, or MP3 will gap), and a short crossfade when switching tracks.

**Pause and background.** Fade music on pause (≤ 300 ms) and stop all audio when the page or app is hidden (see the catalogue). Resume where it makes sense, from the next bar.

## 4. Sound options and accessibility

Basic (Game Accessibility Guidelines): separate volume for music and sound effects (and voice), a mute, and settings reachable before play and from pause on **every** platform. Recommended for anything with more than a handful of sounds:
- Per-category on/off or level (footsteps, UI, ambience, music) so a player can kill the one sound that annoys them without losing the rest.
- A volume slider that changes the sound live and plays a sample on release.
- Choice of sound set or music style, with an instant preview on selection; a play button per category.
- Music tone/register options (more bass, more mids, brighter) for different speakers and ears.
- Visual equivalents for important sounds; mono audio option when stereo carries meaning.
- Haptics paired with key sounds, with their own toggle.

UX checks: the option exists on the player's platform (a "Sound" switch inside a touch-only settings section is invisible on desktop); changes apply without a restart; the preview respects the volume; a setting set to "off" is honoured by every code path, including previews and sounds fired from timers.

## 5. Latency: the budget and where it goes

Input to audible response should be under ~50 ms to feel instant and under ~100 ms to feel connected; beyond ~150 ms it reads as lag or a bug. Rhythm games need calibration (Bluetooth alone is 150–300 ms).

Where the time goes, and what to do:
| Source | Typical cost | Fix |
|---|---|---|
| Output buffer (`baseLatency` + `outputLatency`) | 10–50 ms, 100+ on some Android and Linux setups | `latencyHint: 'interactive'`; nothing else in your control |
| Device waking from idle: phones, PipeWire/PulseAudio and Bluetooth sinks suspend after a few seconds of silence | 100–500 ms, often clips the first sound | Keep-alive: an inaudible signal (e.g. 18 Hz at −80 dBFS) while the game is visible and sound is on; suspend everything when hidden |
| `resume()` after suspension or interruption | 20–300 ms, can need a gesture | Resume on every input event (capture phase); drop sounds whose moment has passed (> ~150 ms) instead of playing them late |
| Lazily decoded files (`decodeAudioData` on first play) | 10–200 ms on the first play of each sound | Decode everything up front; synthesize short sounds |
| Silence at the start of a sample, or a slow attack envelope | 5–50 ms | Trim files; attack ≤ 5–10 ms for feedback sounds |
| Sequencing with `setTimeout` | jitter 4–50 ms, 1 s in background tabs | Schedule with the audio clock (`start(t)`), not timers |
| Main-thread jank before the call | frame-sized | Trigger the sound first in the input handler, then do the work |
| Bluetooth | 150–300 ms | Unfixable; offer a latency offset in timing-critical games |

## 6. Audio bug catalogue (symptom → cause → fix → verify)

**No sound at all until the second tap, or never on one platform.**
Cause: autoplay policy; the context was created before a user gesture and stays `suspended`, or it was created on touch `pointerdown`, which does not count as activation in Chrome (only `pointerup`/`touchend`/`click`/`keydown` do). Fix: create or `resume()` inside a gesture handler (`touchend`, `click`, `keydown`), and resume again on every later gesture while not running. Verify: fresh load on Android Chrome and iOS Safari, first tap makes a sound.

**Works on Android and desktop, silent on iPhone.**
Cause: the ring/silent switch mutes Web Audio in Safari and WKWebView by default; or the context is `interrupted` after a call or Siri and never resumed. Fix: resume on the next gesture; if the game should play in silent mode, set `navigator.audioSession.type = 'playback'` (Safari 16.4+), otherwise tell players in the sound settings. Verify: silent switch on and off, and a phone call mid-game.

**Sounds are sometimes late.**
Cause: see section 5; most often device idle (worse with music off or Bluetooth), sounds queued behind `resume()`, or timers delayed by jank. Fix: keep-alive, gesture resume, drop-if-late, audio-clock scheduling. Verify: log `performance.now()` at input and at scheduling; record a slow-motion video of the tap and the speaker.

**Sounds bunch up and play all at once.**
Cause: scheduling while the context is suspended or while the tab is in the background, then the clock resumes. Fix: only schedule when `state === 'running'`; reset scheduler time on resume. Verify: hide the tab for 30 s, return: no burst.

**Music keeps playing after the app is minimized, or drains battery.**
Cause: nothing suspends the context on `visibilitychange`/`pagehide`. Android WebView keeps running JavaScript after `onPause`. Fix: `audioContext.suspend()` when hidden, `resume()` when visible; also suspend when every sound setting is off or at zero volume. Verify: lock the phone mid-game; check the OS media indicator.

**Volume drops by itself, pumping, "sometimes quiet".**
Cause: limiter/compressor working constantly (low threshold, high ratio, slow release, high bus gain), automatic makeup gain, overlapping ducks, or a duck that never restores. Fix: lower source levels, limiter at −1 dB with fast release, one dedicated duck gain with a guaranteed release. Verify: a peak meter (AnalyserNode) during the busiest moment; music level before and after a fanfare.

**Crackles, clicks, pops.**
Cause: gain or frequency jumps on an audible signal (`setValueAtTime` to a new level, `stop()` at non-zero amplitude), `exponentialRampToValueAtTime` towards 0 (invalid, must be > 0), `cancelScheduledValues` reverting a ramp mid-way (use `cancelAndHoldAtTime` where supported; Firefox lacks it, so fade a separate gain instead), CPU overload (too many voices). Fix: 5–10 ms ramps for every change, stop after the fade, voice limits. Verify: listen on headphones at high volume; Chrome's `chrome://media-internals` or the performance panel for glitches.

**Distortion on wins and big moments only.**
Cause: many voices summed above full scale. Fix: per-note gain for chords, headroom, limiter as safety. Verify: peak meter during the fanfare.

**The music changes only after a few seconds.**
Cause: changes apply at the next bar or the next long note. Fix: fade what's ringing and restart on change. Verify: switch style and time how long until the new style is heard (< 0.5 s).

**Footsteps become a buzz while sliding or auto-walking.**
Cause: one sound per cell at a fast step rate. Fix: per-sound rate limit or a rolling texture. Verify: slide across a long corridor.

**Settings change nothing until restart / slider does nothing.**
Cause: gain read once at creation. Fix: route through a bus gain and update it live with `setTargetAtTime`. Verify: drag the slider while music plays.

**A sound option is missing on one platform.**
Cause: the control lives in a section gated by platform (touch-only, phone-only CSS). Fix: put sound settings in their own section shown everywhere. Verify: open Settings on desktop, phone and tablet.

**"Off" isn't off.**
Cause: some path ignores the setting (previews, timers, a sound fired from a `setTimeout` after the setting changed, music scheduled before the toggle). Fix: check the setting at play time in one central `sfx()` function; fade and stop music on toggle. Verify: turn each option off and walk the whole journey.

**Audio errors after many minutes, or too many contexts.**
Cause: a new AudioContext per sound (Chrome allows only a few), buffers created per play, live-node lists that grow forever. Fix: one context; cache buffers; prune lists of scheduled voices. Verify: memory and node count after 20 minutes.

**Old Safari crash on start.**
Cause: `new webkitAudioContext({ ... })` with options, or no `createStereoPanner`. Fix: try with options, fall back to none; feature-detect the panner. Verify: Safari 14 or an old iPad.

## 7. Web Audio implementation checklist

- One `AudioContext`, created or resumed in a gesture; `latencyHint: 'interactive'`.
- Bus graph: SFX bus and music bus (each with its own volume gain) → master → limiter (−1 dB, fast) → destination. A separate duck gain on the music bus.
- One central `sfx(name)` that checks settings, picks the variant, applies rate limits and pan, and drops sounds that would land late.
- Envelopes on every voice (attack 1–10 ms, exponential decay to 0.0001), stop after the decay.
- Music scheduler on the audio clock, only while running; reset on resume and visibility change.
- Suspend on hidden; resume on visible and on every gesture; keep-alive while visible.
- Shared noise buffer; no per-play allocation of large buffers.
- Feature-detect: `StereoPannerNode`, `cancelAndHoldAtTime`, `navigator.audioSession`.
- A test hook that logs which sounds played (name, variant, time), so automated tests can assert on audio.

## 8. Testing audio

- **Speakers:** phone speaker, cheap earbuds, good headphones, Bluetooth. Bass and harshness problems only show on some.
- **Muted playthrough:** is any essential information lost?
- **Fatigue:** 20 minutes of normal play; note the first sound you'd turn off.
- **Latency:** slow-motion video (240 fps) of a tap and the speaker; count frames.
- **Lifecycle:** first load, first tap, background and back, lock screen, phone call (iOS), headphones unplugged, every sound option off and on, volume at 0 and 100.
- **Automated:** in a headless browser, use real input events (WebDriver actions) so user activation is granted, inject an error collector before the game loads, expose a played-sounds log, and assert on it (e.g. "after pressing an arrow, a step or bump played"; "after a win, the fanfare played and the music duck went below 1"; "with sound and music off, `audioContext.state` is `suspended`").

## 9. Sources

- Chris Wilson, "A Tale of Two Clocks: Scheduling Web Audio with Precision" (web.dev / HTML5 Rocks).
- MDN: Web Audio API best practices; Autoplay guide for media and Web Audio APIs; `AudioContext.baseLatency` / `outputLatency`; `DynamicsCompressorNode`.
- W3C Web Audio API specification (DynamicsCompressor makeup gain, automation rules).
- WebKit blog: "Web Audio on iOS" and the Audio Session API.
- Game Accessibility Guidelines (gameaccessibilityguidelines.com): separate volume controls, visual equivalents for sound, mono audio.
- Karen Collins, *Game Sound* (MIT Press, 2008): functions of game audio, adaptive music.
- Martin Jonasson & Petri Purho, *Juice It or Lose It* (2012); Jan Willem Nijman, *The Art of Screenshake* (2013).
