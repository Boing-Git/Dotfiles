# Game feel and juice

"A juicy game feels alive and responds to everything you do: tons of cascading action and response for minimal user input." (Martin Jonasson & Petri Purho, *Juice It or Lose It*, 2012)

Game feel is where engagement (emotion) and usability (feedback) overlap: juice tells the player *what happened* and makes it *feel good*.

## The core loop of feedback

For every meaningful player action and game event, ask whether it has:
1. **Anticipation**: a wind-up, a squash before a jump, a charge glow.
2. **Action**: the thing itself, fast and readable.
3. **Reaction / follow-through**: impact, particles, sound, screen response, settle/wobble.

Input-to-response latency should feel instant: visual response within ~50–100 ms of input. Delayed response reads as "laggy" or "broken" even when it's a deliberate animation. Respond immediately, and play the long animation afterwards.

## Juice toolbox (cheapest first)

From *Juice It or Lose It* and Vlambeer's *The Art of Screenshake* (Jan Willem Nijman, ~30 tricks):

- **Sound on everything.** The single biggest cheap win. Pickups, button presses, footsteps, bumps, UI open/close. Vary pitch slightly (±5–10%) per play to avoid repetition fatigue. Rising pitch for streaks/combos (each consecutive pickup a semitone higher) is very satisfying.
- **Tweening / easing.** Nothing should move linearly or teleport. Use ease-out for things arriving, ease-in for leaving, back/elastic overshoot for playful pops. (Reference curves: easings.net.)
- **Squash & stretch / scale punch.** On impact or pickup, scale to ~1.2× then settle back over 100–200 ms. Buttons dip to ~0.95× on press.
- **Particles.** Bursts on pickups, dust on landing/turning, trails behind fast things, shards on breaking. Short-lived and plentiful.
- **Screen shake.** Small, short, decaying, proportional to the event. Shake on big impacts only, or it becomes noise. Always provide a reduced-motion option that disables it.
- **Hit-stop / "sleep".** Freeze for a few frames (~30–100 ms) on a big hit to let the brain register it. Genre-dependent: great in brawlers and platformers, can feel like a stutter in precise top-down movement games. Test it.
- **Flash.** A one-frame white flash on the hit object or a brief screen flash on big events. Keep within photosensitivity limits: no rapid repeated flashing.
- **Camera.** Smooth follow (lerp), slight look-ahead in the movement direction, small kick on impacts.
- **Knockback / recoil.** On enemies, on the player's weapon. Not on the player if precise control matters.
- **Permanence.** Leave evidence of what happened: trails, footprints, debris, opened doors. It makes the world feel affected by the player.
- **Life in idle things.** Blinking, breathing, bobbing collectibles, gentle background movement, things that react when the player is near.
- **Colour & light.** Glow on collectibles and goals, saturated accents on interactive things, desaturated background.
- **Music that reacts.** Layers that add intensity as danger rises; stingers on big moments.

## Juice for UI specifically

- Buttons: hover lift, press dip, release bounce, click sound. Disabled buttons look and sound disabled.
- Numbers: count up rather than snap; pulse on change; float "+10" popups from where points were earned toward the score.
- Panels: slide/fade in with ease-out in 150–300 ms; never block input for long animations.
- Rewards: reveal in sequence (stars one at a time with rising pitch), not all at once.
- Progress bars: fill smoothly; a "ghost" trailing bar shows how much was just lost or gained.

## Cautions

- **Juice must clarify, not obscure.** If effects hide the playfield or the player loses track of their character, it's too much. Effects should point at what matters.
- **Proportionality.** Big events get big feedback; small events get small feedback. If everything explodes, nothing feels big.
- **Respect reduced motion.** Honour `prefers-reduced-motion` on web; offer toggles for shake, flash and camera motion.
- **Performance.** Pool particles, cap counts on low-end/mobile, avoid layout-thrashing CSS animations in web games (animate `transform`/`opacity`).
- **Don't juice to hide bad design** (Folmer Kelly, *Don't Juice It or Lose It*). Polish amplifies a good core loop; it doesn't fix a boring one.

## Music and sound

Music is the cheapest large source of emotion in a small game, and a game without it often feels "flat" even when every interaction has feedback.

- **Have some.** Even a quiet loop or ambient bed changes perceived quality. A web game can generate music with Web Audio (oscillators, a filter, an echo) and ship no files.
- **Make it react to play (adaptive music):** add layers or brightness as tension rises (near the goal, low on time, boss); thin it out in calm moments. Peggle's "Ode to Joy" on the final peg shows how much a music cue can carry a moment.
- **Duck it under key sounds:** lower the music for a few seconds during win fanfares and important cues, so they land.
- **Respect the player:** separate music and sound-effect controls, plus a volume slider (Game Accessibility Guidelines, basic level). Fade out on pause and when the tab or app is in the background. Start only after the first user input (browsers block autoplay anyway).
- **Avoid fatigue:** vary it (chord progression, random melody notes, several tracks), keep it low in the mix, and avoid harsh high frequencies in long loops.
- **Verify:** play 20 minutes straight; if you'd turn it off, players will too.

For mixing levels, latency, sound options, generative-music scheduling and a catalogue of audio bugs (late, missing, pumping, clicking, playing in the background), see `audio.md`.
