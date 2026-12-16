# Reward system expert

Use this hat for **what the player gets and how it feels to get it**: the results screen after a
run, XP and levels, currencies and shops, unlocks, timed rewards (hourly / daily / weekly),
streaks, chests and boxes, and the sound, motion and vibration that make a reward land.

The core idea: **a reward is two things, the value and the ceremony.** A small value with a
great ceremony feels big; a big value dumped into a label feels like nothing. And the ceremony
must be honest: it celebrates what the player actually did.

## Contents
1. Anatomy of a reward ceremony (Duolingo's lesson end, beat by beat)
   1b. Opening a chest (Duolingo's chest, and the slow-chest mistake)
2. The layers: motion, sound, vibration, words
3. Economy: sources, sinks, prices, timed rewards
4. 20 reference games for rewards
5. Dark patterns to refuse
6. Ceremony checklist
7. Sources

---

## 1. Anatomy of a reward ceremony: Duolingo's lesson end

Duolingo's end-of-lesson sequence is the best-studied short reward ceremony in mobile. It runs
as a series of separate beats, each with one thing to look at, so the player reads every one:

1. **The title beat.** "Lesson complete!" in big type with the mascot (or a character) celebrating. One line, one character, a fanfare. This beat says *you finished*.
2. **The stat boxes.** Three boxes pop in one after another, each with a coloured header band and a big value: **Total XP**, **Time** (e.g. "Speedy 2:31"), **Accuracy** ("Amazing 95%"). Each box springs in (scale-up overshoot), its number counts up, and each landing has a tick sound and a light haptic tap. The header words grade the result kindly ("Good", "Great", "Amazing"), so even an average run gets a compliment that's true. This beat says *here's how you did*.
3. **The sentence.** A short line that congratulates and specifies ("You're on fire! 5 lessons today"). Words make the numbers mean something.
4. **The streak beat.** On the first lesson of the day: a big flame, the streak number, and a row of the week's days. **Pieces of light flow into today's circle**; when it fills, the circle pops, the number ticks up (6 → 7), a rising chime plays and the phone gives a stronger buzz. This beat says *you kept your promise to yourself*. On later lessons the same day it is skipped: the ceremony scales with what's new.
5. **Progress beats.** League position, daily quests filling, and occasionally a **chest/box** to tap open. Each is optional and appears only when something changed.
6. **Continue.** One big primary button, always in the same place, so a player who wants out can leave in one tap.

What to take from it, as principles:
- **Sequence, don't stack.** One thing moves at a time; the eye is never asked to read two animations at once.
- **Count up, don't print.** Numbers that roll up from zero are read; numbers that appear are skipped.
- **Every landing has three channels:** a visual pop, a sound, a haptic tap, with the size of each matching the size of the event (tick < chime < fanfare; 8 ms < 20 ms < a pattern).
- **Only what's new gets a beat.** The streak animation plays once a day; a level-up beat only on a level-up.
- **Skippable.** A tap finishes the current beat instantly (jump to final values) and never loses information.
- **Grade kindly and truthfully.** Find the best true thing to say about the run.

## 1b. Opening a chest

Duolingo's chest (rare/mega quest chests) is a model of a **short** box opening. Beat by beat:

1. **The chest is already there.** A full-screen background in the chest's tier colour, the tier word in
   big type ("RARE", "MEGA"), the chest in the middle with a few twinkles around it, and "Tap to open!"
   under it. No drop-in, no wait: the first frame is ready for the tap.
2. **One tap opens it.** The lid lifts in a burst of light (a soft cone of rays) and white sparkle shards
   fly up out of it. About a second, then it moves on by itself.
3. **The payoff screen.** Plain background, the value as the headline ("+25 GEMS"), the reward drawn as a
   generous pile, the running total in the corner, and **one** big button ("Claim next reward" when
   another chest is queued, so several chests chain without going back to a list).

What it does right, as principles:
- **The value is already earned, so the ceremony is a treat, not a toll.** Opening takes one tap and about
  a second; the reward is readable within ~1.5 s of the tap.
- **One input, one big response.** The tap is answered instantly (squash, light, sparkles); the player
  never wonders whether the tap counted.
- **Anticipation lives in the still screen, not in delays.** The tier colour, the tier word and the
  twinkles build the excitement *before* the tap, costing the player nothing.
- **The particles are the reward.** What bursts out turns into (or is) the thing you got, so the eye
  follows the burst straight to the total.
- **Tier = colour = size.** Rarer chests get a different colour and a bigger chest, readable at a glance.

The slow-chest mistake (a real case, aMAZEd before v1.66) and why each part hurt:
| What it did | Why it hurt | What replaced it |
|---|---|---|
| Chest dropped in from the top, ~1.3 s before it could be touched | A wait before the player may act reads as lag | Chest springs in (≈0.4 s) and accepts the tap from the first frame |
| Three knocks needed to open it | Work before the reward; taps 2 and 3 carry no new information | One tap |
| A 1.15 s tremble ("charge") after the last knock | A second wait after the player already acted | Squash 110 ms, then the lid pops |
| Gems flew to the pile one by one over ~4 s | The payoff was spread so thin it stopped being a moment | All gems out at once, landing in a ~0.6 s stream while the total counts up |
| Total, line, next-chest text and Continue appeared over 3.3 s | Continue was 10+ s away; players tap through ceremonies they can't skip | Total at 0.2 s, words at 0.4 s, Continue at 0.6 s; any tap skips to the end |
| Dark near-black scrim | Read as a modal warning, not a treat | Bright tier-colour background (white text ≥ 4.5:1) |
| Plain sparkle/confetti and separate gems | Two particle systems competing for the eye | Sparkles that turn into the gems on their way to the pile |

Rule of thumb: **tap → reward readable ≤ 1.5 s; tap → Continue ≤ 1 s; any tap skips.** Spend the
excitement budget on the still "ready" screen and on the one moment of the tap, never on waits.

## 2. The layers

**Motion.** Spring in with overshoot (scale 0.6 → 1.05 → 1, ~400 ms); stagger siblings by 120–200 ms; count-ups ease out over 400–700 ms; a fill (bar, circle) ends with a pop. Respect reduced motion: show final states, keep the sound.

**Sound.** A rising series for accumulation (each piece/tick a step higher: 2 semitones), a chord on completion, a bigger chord or fanfare for a record. Duck the music while the ceremony plays. Keep ticks short (30–150 ms) and quiet so they don't fatigue.

**Vibration (haptics).** Light taps for ticks (5–10 ms), a medium pulse for a box landing (15–20 ms), a pattern for the climax ([20, 40, 60]). Always behind a setting; never on every frame.

**Words.** A cheer that varies (never the same twice in a row), a specific sentence ("3 stars, no wasted steps"), and the next goal ("next star at 85%"). The next goal is the bridge to "one more go".

## 3. Economy: sources, sinks, prices, timed rewards

**Write the table first.** For every currency, list sources (what gives it, how much, how often) and sinks (what it buys, at what price). Estimate a typical player's daily income, then set prices in *days*:
- First purchase: within the first session or day (teaches the loop).
- Most items: 2–7 days each.
- The top item: about a month.
- Rising prices create the real choice: *buy the one I can afford now, or save for the one I want*.

**Earned income should dominate.** Playing well should earn more than waiting. A rule of thumb: one run ≈ the smallest timed reward; a day's timed rewards ≈ a few runs.

**Timed rewards (3-hour / daily / weekly).**
- 3-hour: small, a thank-you for dropping by (≈ one run).
- Daily: on the calendar day, not a rolling 24 h (a rolling timer drifts later each day and punishes routine). Worth a couple of runs.
- Weekly: on a fixed weekday, worth a meaningful chunk (≈ a cheap item).
- **They wait for the player.** A reward that's ready stays ready; there is no "you missed it". Show "Back in 2 h 10 min", not a countdown that creates panic. A small dot on the button when one is ready; no push notifications that guilt.

**Streaks with forgiveness.** Count days played; let one missed day not break it (a free "freeze"); never sell streak protection.

**Grandfather old progress.** When switching from unlock-by-level to buy-with-currency, keep everything players already earned.

## 4. 20 reference games for rewards

| Game | What to learn |
|---|---|
| Duolingo | The lesson-end sequence above; streaks with freezes; stat boxes; kind grading. |
| Peggle | Extreme Fever: slow-motion, Ode to Joy, rainbows, a score rush. The climax is louder than anything else in the game. |
| Candy Crush Saga | End-of-level star bar and "Sugar Crush" bonus cascade: the ceremony keeps paying out after you've won. |
| Clash Royale | Chest opening: anticipation (shake, glow by rarity), cards revealed one by one. Caution: timers that sell skips. |
| Hearthstone | Pack opening: rarity tells before the reveal (glow colours), tap to flip each card. |
| Overwatch | Play of the Game and endorsements: the ceremony shows *other* players' moments too. |
| Rocket League | Post-match XP bar with a level roll-over and the next unlock previewed. |
| Hades | Rewards as choices (boons), and resources that matter after death: failure still pays. |
| Vampire Survivors | The treasure chest slot-machine reveal. Caution: borrow the excitement, not the gambling. |
| Mario Kart | The podium: everyone's result shown, your character celebrates or sulks. |
| Celeste | Strawberries: optional, visible rewards that say "an expert route exists here". |
| Stardew Valley | The end-of-day shipping tally: income counted up item by item. |
| Animal Crossing | Daily rhythm: small daily gifts, nothing lost by skipping. |
| Pokémon GO | Daily first-catch bonus and a 7-day streak box. |
| Wordle | The share grid: the reward is a story you can tell others. |
| Tetris Effect | Zone: the reward for mastery is a change in how the game feels. |
| Beat Saber | Combo multiplier and end-of-song rank letter with a count-up score. |
| Threes | Ending: every tile's value counted up on the board, the score revealed piece by piece. |
| Fortnite / Apex Legends (battle pass) | Clear visible track of what's next; caution: FOMO seasons. |
| Star Wars Battlefront II (2017) | Caution: progression locked behind paid loot boxes; see anti-exemplars.md. |

## 5. Dark patterns to refuse

- Rewards that expire, or timers that only paid currency can skip.
- Paid loot boxes or chests with hidden odds.
- Streak guilt ("Your owl is sad"), paid streak protection.
- Prices just above typical earnings so a top-up is "needed".
- Ceremonies so long they can't be skipped, or that hide the Continue button.
- Rewards for absence-of-quitting (logging in) far larger than rewards for playing.

## 6. Ceremony checklist

- [ ] Each beat shows one thing; beats are staggered, not simultaneous.
- [ ] Numbers count up; the final values are shown instantly on skip or reduced motion.
- [ ] Every landing has a visual pop, a sound and (behind a setting) a haptic, sized to the event.
- [ ] Only new things get a beat (the streak once a day, level-up only on level-up).
- [ ] A specific, true sentence and the next goal are on screen.
- [ ] The primary button is in the same place every time and works from the first frame (after a short accidental-tap guard).
- [ ] A chest or box opens with one tap; the reward is readable ≤ 1.5 s after it and any tap skips to the end (section 1b).
- [ ] Nothing in the ceremony makes the player wait before they may act (no drop-ins, charge-ups or trickles that block input).
- [ ] The economy table exists: daily income and each price in days.
- [ ] Timed rewards wait; nothing expires; nothing is sold to skip.

## 7. Sources

- Duolingo blog, "The habit-building research behind your Duolingo streak" (2022) and "How Duolingo designs for delight" posts; Duolingo's lesson-end UI as shipped (observed).
- PopCap, Peggle postmortem and "Extreme Fever" design talks (GDC 2008–2010).
- Supercell, Clash Royale chest design (GDC 2016 talk on progression).
- Jeff Kaplan / Blizzard on Play of the Game and endorsements (developer updates, 2016–2018).
- Celia Hodent, *The Gamer's Brain* (2017), chapters on motivation and rewards.
- Ramin Shokrizade, "The Top F2P Monetization Tricks" (Gamasutra, 2013), for the dark-pattern list.
- Jesse Schell, *The Art of Game Design*, lenses on reward and economy.
