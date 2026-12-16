# Retention playbook: what makes players stick, from 24 games

Use this file when the question is "why don't players come back?" or "how do I make this stickier?". Every technique here is something players *enjoy*; the dark patterns that also raise numbers are listed separately at the end, with the honest alternative for each.

## Contents
1. Pick by diagnosis (which problem are you solving?)
2. Pick by game type
3. The 24 techniques
4. Dark patterns: don't, and what to do instead
5. Measuring it
6. Sources

**Legend:** **†** = a widely known feature or critique that isn't in the listed sources. Describe it as common knowledge, not as a documented fact.

---

## 1. Pick by diagnosis

Retention problems have a place in the player journey. Find where players leave, then pick from that row. Don't add retention systems to a game whose core loop isn't fun yet: they amplify fun, they don't create it.

| Where players leave | Likely cause | Techniques to consider |
|---|---|---|
| First minute | Don't get it, no early reward | 6 Fast first reward · 13 Teach-by-level (see engagement.md) |
| After the first failure | Failure feels like wasted time | 1 Failure that advances · 2 Instant retry · 3 Show how close |
| After a few runs | Nothing new; no goals | 6 Visible locked slots · 7 Unlocks that change play · 8 Self-raised difficulty · 12 Mastery goals |
| After the first session | No reason to return tomorrow | 4 One shared daily · 9 Forgiving streaks · 16 Daily rhythm |
| After a week | Plateau, mastery feels flat | 10 Compare with your past self · 8 Self-raised difficulty · 19 Collections |
| Never told friends | Nothing to share | 4 Spoiler-free share · 21 Talk without voice |
| Wins feel flat | Weak payoff | 5 Over-the-top celebration · 15 End-of-session summary |

## 2. Pick by game type

| Game type | Strongest fits | Usually wrong fit |
|---|---|---|
| Short-session arcade / time trial (maze, runner, platformer) | 2, 3, 5, 10, 12, 4, 17 | Long narrative hooks (1 as story) |
| Daily puzzle | 4, 9, 15 | Grinding XP, loot |
| Roguelike / run-based | 1, 6, 7, 8, 18 | Daily login rewards |
| Story / adventure | 1 (story), 13, 19 | Leaderboards, streaks |
| Multiplayer / competitive | 10, 21, 20, 22 | Pay-to-progress |
| Cozy / sim | 15, 16, 19, 23 | Timers, pressure |
| Mobile casual | 6, 14, 5, 2 | Energy systems (see section 4) |

---

## 3. The 24 techniques

Each entry: **What** the game does · **Why** it works · **Use when** · **Don't use when** · **How** · **Ethics line** · **Verify**.

### Turning failure into progress

**1. Failure that advances something: Hades (Supergiant, 2020)**
- What: dying returns you to the House, where the story moves on, characters react to how you died, and permanent upgrades are bought. Kasavin: they designed the moment of death to be something players "almost look forward to".
- Why: removes the "wasted attempt" feeling (competence and meaning, see engagement.md).
- Use when: failure is frequent and runs are long enough that losing hurts.
- Don't use when: runs are seconds long; the retry *is* the reward (use 2 instead).
- How: give every failed attempt one persistent gain: a line of story, a currency, a codex entry, or XP. Make the gain visible on the failure screen.
- Ethics line: don't make the persistent gain mandatory grind to beat the game.
- Verify: retry rate after the first failure; session length.

**2. Instant retry: Super Meat Boy (Team Meat, 2010)**
- What: infinite lives, near-instant respawn, short levels, goal always in sight. The postmortem: "Remove lives, reduce respawn time, keep the levels short and keep the goal always in sight."
- Why: failure costs seconds, so trying again is a reflex, not a decision.
- Use when: skill-based, short attempts.
- Don't use when: failure should carry weight (survival, strategy). Critics also argue ultra-fast respawns can encourage mindless retrying over learning.
- How: one input from failure to playing, under 2 s; no confirm dialogs; keep state (position or checkpoint) where possible.
- Ethics line: none special.
- Verify: time from failure to the next input; attempts per session.

**3. Show how close you got: Geometry Dash (RobTop)**
- What: a percentage progress bar, and your best percentage is shown on failure; practice mode with checkpoints. Players treat dying at 80–98% as "progression".
- Why: a near-miss is motivating; a visible personal best turns a failure into a record.
- Use when: there's a measurable distance to the goal (percent, steps, time).
- Don't use when: progress can't be measured honestly.
- How: show the distance reached and the best-ever on the fail screen ("87%, best 91%"); offer a no-stakes practice mode.
- Ethics line: don't fake near-misses (rigging outcomes to look close is a slot-machine trick).
- Verify: retry rate after a near-miss vs. after an early fail.

### Daily rhythm and sharing

**4. One shared daily puzzle, spoiler-free share: Wordle (Josh Wardle, 2021)**
- What: one puzzle a day, the same for everyone; a results grid that shows how you did without revealing the answer. The creator credited the one-puzzle-a-day format; the share grid was invented by a player and then built in. It grew from about 90 to 300,000+ daily players in two months.
- Why: scarcity prevents burnout; a shared puzzle becomes a social ritual; the share grid is a recommendation.
- Use when: a seeded, comparable challenge is possible.
- Don't use when: there's nothing comparable between players.
- How: seed the daily challenge by date; one ranked attempt per day (free practice can be unlimited); a one-tap share of a text/emoji summary with no spoilers and a link.
- Ethics line: don't punish missing a day.
- Verify: daily return rate; share taps; new players arriving from shares.

**9. Streaks with forgiveness: Duolingo**
- What: a daily streak, plus Streak Freezes that protect it when you miss a day. Duolingo reports that learners on 7+ day streaks were 3.6× more likely to finish a course; two freezes raised daily active learners by 0.38%.
- Why: a commitment device; forgiveness removes the "it's broken, why bother" cliff.
- Use when: the habit itself is good for the player and sessions are short.
- Don't use when: the game is about long sessions, or a streak would push players to play when they don't want to.
- How: count days played; show it quietly; give free forgiveness (1–2 missed days, or a weekend pass) before the streak breaks; celebrate milestones.
- Ethics line: never sell streak protection, never send guilt notifications ("you're letting X down"). Critics point out streaks can drive empty engagement rather than value.
- Verify: day-7 and day-30 return; how many users return after a broken streak.

**16. Real-time daily rhythm: Animal Crossing (Nintendo) †**
- What: the world runs on the real clock; a few small things change each day.
- Why: a gentle reason to visit, no pressure to play long.
- Use when: cozy, low-stakes games.
- Don't use when: competitive or action games.
- How: small daily variations (a new seed, an item, a visitor) that can't be missed in a harmful way; let them stack up rather than expire.
- Ethics line: missed days must not cost anything.
- Verify: return days per week vs. session length.

### Payoff and celebration

**5. An over-the-top win moment: Peggle (PopCap, 2007)**
- What: hitting the last orange peg triggers slow camera, rainbows, fireworks and Beethoven's "Ode to Joy" ("Extreme Fever"). PopCap's account: it began as a simple message and was pushed to be "as outlandish as possible"; testers loved it.
- Why: proportional, memorable emotion for the key moment (Hodent: presentation shapes perceived value).
- Use when: there's a clear climactic moment (level clear, record).
- Don't use when: the moment is frequent (it becomes noise) or the tone is serious.
- How: build up (slow-motion or a camera zoom before the final hit) → a burst of visual, sound and music → a quick, skippable tally.
- Ethics line: none special.
- Verify: replay rate after a win; whether players describe the moment unprompted.

**15. An end-of-session summary: Stardew Valley (ConcernedApe) †**
- What: each in-game day ends with a summary of what you earned and achieved, then the next day begins ("one more day").
- Why: closure plus a fresh start; a natural moment both to stop and to continue.
- Use when: sessions have a natural end (day, run, level).
- Don't use when: there are no natural breaks.
- How: show gains (XP, items, records) with a short count-up; end on a preview of what's next.
- Ethics line: don't hide the stopping point; respect players who want to stop.
- Verify: the share of sessions that continue past the summary.

### Unlocks and long-term goals

**6. Fast first reward, visible locked slots: Vampire Survivors (poncle, 2022)**
- What: you're playing within seconds; the first level-up comes within a minute or two; a large grid of locked characters and weapons shows what's still to find. Its creator has cited his casino-game background, while analysts note the game favours the player.
- Why: early competence; locked slots are open loops (the Zeigarnik effect, see engagement.md).
- Use when: there's a catalogue of unlockable variety.
- Don't use when: there's nothing meaningful to unlock (empty slots feel like padding).
- How: show the locked items as silhouettes with the unlock condition, and deliver the first unlock within the first session.
- Ethics line: unlock by play, never by paying.
- Verify: time to the first unlock; unlock-driven return visits.

**7. Unlocks that change how you play: Balatro (LocalThunk, 2024)**
- What: wins unlock new decks, jokers and higher stakes; each run combines rule-changing modifiers. No in-app purchases, energy or login rewards.
- Why: variety and new decisions, not just bigger numbers.
- Use when: the systems can combine.
- Don't use when: unlocks would only be cosmetic or stat bumps (use 14 or 19 instead).
- How: tie unlocks to accomplishments ("win with X"), make each one open a new strategy, and show what an unlock does before it's earned.
- Ethics line: avoid gambling presentation where real money is involved.
- Verify: unique strategies used per player; return after an unlock.

**8. Self-raised difficulty: Slay the Spire's Ascension (Mega Crit) †**
- What: beating the game unlocks the next difficulty tier, one modifier at a time.
- Why: keeps mastery players in flow (sawtooth difficulty) without hurting newcomers.
- Use when: experienced players run out of challenge.
- Don't use when: the base game is still too hard for most players.
- How: optional tiers, each adding one clear modifier, unlocked by winning the previous one; show the current tier proudly.
- Ethics line: none special.
- Verify: share of players who reach tier 1+; retention of players past the base game.

**12. Mastery goals per level: stars/medals (Angry Birds, Cut the Rope, many mobile puzzle games) †**
- What: 1–3 stars per level for doing it well, with the next star's requirement visible.
- Why: competence goals with a clear next step; replaying old levels has a purpose.
- Use when: there's a measurable skill dimension (time, efficiency, moves).
- Don't use when: the best performance is luck.
- How: set thresholds from playtest data (e.g. ~70/85/95th percentile); always show what the next star needs.
- Ethics line: never gate progress behind three stars.
- Verify: replay rate of completed levels.

**13. Optional collectibles that mean nothing but mastery: Celeste's strawberries (Maddy Makes Games) †**
- What: optional, hard-to-reach collectibles that give no power, only pride (the game says so).
- Why: lets skilled players set their own challenge without gating anyone.
- Use when: there's spatial or skill content to hide them in.
- Don't use when: collecting would be tedious backtracking.
- How: place collectibles on harder optional routes; count them per level; no power reward.
- Ethics line: none special.
- Verify: collectible completion rate vs. retention.

**14. Cosmetic unlocks for self-expression: Mario Kart (Nintendo), Fortnite †**
- What: characters, karts or skins unlocked through play.
- Why: self-expression (Hodent's motivation pillar); visible to others.
- Use when: the player has an avatar or something visible.
- Don't use when: there's no player representation.
- How: unlock cosmetics by level or achievement; show the next unlock on the progress bar.
- Ethics line: if any are sold, never sell them through random boxes; keep plenty earnable.
- Verify: share of players who change their cosmetic; return after an unlock.

**17. Account level / XP: many games (e.g. Fortnite, Brawl Stars) †**
- What: every match earns XP toward a level; levels give rewards.
- Why: a progress bar that always moves, even after a loss.
- Use when: there are things to give at levels (cosmetics, modes).
- Don't use when: levels would be empty numbers.
- How: XP for finishing, bonuses for skill (stars, records), a "first win of the day" bonus; a fast early curve that slows later; show the next reward on the bar.
- Ethics line: no XP boosters for money; no expiring XP.
- Verify: sessions per day; return the next day.

**18. Permanent progress between runs: Rogue Legacy, Dead Cells †**
- What: currency or unlocks carry over from failed runs.
- Why: every run counts, even failures (the cousin of technique 1).
- Use when: runs are long and hard.
- Don't use when: you want pure skill runs (then offer it as an option).
- How: persistent upgrades with diminishing returns; a clear tree of what's next.
- Ethics line: don't make it so strong that skill stops mattering.
- Verify: completion rate; retries per player.

**19. Collections with visible gaps: Pokémon's Pokédex, Hollow Knight's Hunter's Journal †**
- What: a catalogue that shows what you've found and outlines what you haven't.
- Why: completion drive; gaps are open loops.
- Use when: there are many distinct things to find.
- Don't use when: the items are interchangeable.
- How: a codex screen with silhouettes and a count ("12 / 40"); a hint for the next one.
- Ethics line: no paid shortcuts to completion.
- Verify: codex opens; completion percentage over time.

### Social and comparison

**10. Compare with your past self: Overwatch (Blizzard)**
- What: end-of-match stats compared with your career average (Hodent: reappraising losses).
- Why: most players aren't top of a global board; personal improvement is always achievable.
- Use when: performance is measurable.
- Don't use when: there's only one stat.
- How: show "+2.2 s from your best" / "best efficiency this week" on the results screen; offer a personal history.
- Ethics line: none special.
- Verify: retention of players outside the top 10%.

**20. Fair leaderboards: like-for-like boards (racing and puzzle games) †**
- What: boards split by track, size, mode or seed; friends' boards.
- Why: a fair, beatable rival list motivates; a global top-100 discourages most players.
- Use when: there's a comparable score.
- Don't use when: the scores aren't comparable or cheating is trivial.
- How: rank only like-for-like runs; default to friends or "around you"; show percentile.
- Ethics line: keep assisted or cheated runs separate.
- Verify: leaderboard opens per player; return after being overtaken.

**21. Talk without voice: Apex Legends' ping (Respawn, 2019)**
- What: one contextual button marks a target, and your character says it aloud. Strangers can coordinate; many games adopted it.
- Why: relatedness without social anxiety; cooperation makes matches memorable.
- Use when: there's cooperative multiplayer.
- Don't use when: single-player.
- How: one input that marks context-aware targets; a wheel for more; spam limits.
- Ethics line: none special.
- Verify: team-play retention vs. solo.

**22. Seasons with a clean slate: competitive ranked seasons (Rocket League and others) †**
- What: ranks partly reset each season, with season rewards.
- Why: a fresh climb and a reason for lapsed players to return.
- Use when: there's competitive ranking with a large community.
- Don't use when: the player base is small (empty matchmaking).
- How: soft reset, placement matches, cosmetic season badges.
- Ethics line: no FOMO-only rewards that can never be earned again.
- Verify: return of lapsed players at season start.

### Self-directed play

**23. Self-set goals in an open sandbox: Minecraft (Mojang) †**
- What: few imposed goals; players invent their own; achievements are suggestions.
- Why: autonomy (Hodent's motivation pillar).
- Use when: there's a creative or sandbox core.
- Don't use when: the game is a tight challenge.
- How: tools for creation, optional achievements as idea prompts, sharing of creations.
- Ethics line: none special.
- Verify: session variety; creation counts.

**24. Short chapters with a satisfying close: Monument Valley (ustwo) †**
- What: a few minutes per chapter, each a complete, beautiful piece.
- Why: low commitment to start, a sense of completion to stop on, and curiosity about the next.
- Use when: there's a premium or story puzzle game.
- Don't use when: the game is endless.
- How: chapter lengths of 5–15 minutes; a clear end and a teaser of the next.
- Ethics line: none special.
- Verify: chapter completion funnel.

---

## 4. Dark patterns: don't, and what to do instead

These raise short-term numbers and destroy trust. Flag any you find as Sev 2+ (see SKILL.md) and offer the alternative.

| Dark pattern | Why it's harmful | Honest alternative |
|---|---|---|
| Energy/lives that block play until you wait or pay † | Punishes engagement; monetises frustration | Unlimited play; bonuses for the first game of the day (17) |
| Random paid loot boxes † | Gambling mechanics with real money | Direct unlocks, shown up front (6, 14) |
| FOMO: rewards that disappear forever † | Anxiety, not fun; punishes life | Rotating content that returns; evergreen unlocks |
| Guilt notifications ("X misses you") † | Manipulative | No notifications, or opt-in useful ones ("today's daily is ready") |
| Streaks that break harshly, or paid streak repair | Turns play into an obligation | Free forgiveness (9) |
| Fake near-misses | Deceptive (slot-machine technique) | Honest progress display (3) |
| Pay to skip waits or grind | Designing friction to sell its removal | Remove the friction |

## 5. Measuring it

- **D1 / D7 / D30 return:** the share of new players who come back on day 1, 7 and 30.
- **Session funnel:** where in the first session players stop (first minute, first failure, first win).
- **Retries per failure** and **replays per win:** short-loop stickiness.
- **Feature-linked return:** do players who got an unlock or a record return more than those who didn't? This tells you which hooks actually work.
- Change one thing at a time, and compare against the period before.

## 6. Sources

- Hades: gamedeveloper.com "How Supergiant weaves narrative rewards into Hades' cycle of perpetual death"; vice.com interview with Greg Kasavin; gameshub.com Kasavin feature.
- Super Meat Boy: gamedeveloper.com "Postmortem: Team Meat's Super Meat Boy"; critical-gaming.squarespace.com (critique).
- Geometry Dash: geometry-dash.fandom.com "Pause Menu"; Steam community discussions.
- Wordle: Wikipedia "Wordle"; slate.com interview with Josh Wardle (Jan 2022).
- Peggle: peggle.fandom.com "Making of Peggle"; Wikipedia "Peggle"; randsinrepose.com "Rainbows and Unicorns".
- Duolingo: Duolingo blog "The habit-building research behind your Duolingo streak" (Osman Mansur, 2022), as summarised by yukaichou.com; dev.to critique.
- Vampire Survivors: kokutech.com design analysis; jboger.substack.com; benjaminglover.substack.com.
- Balatro: armchairarcade.com review; kokutech.com.
- Overwatch: celiahodent.com, GDC17 "The Gamer's Brain, part 3".
- Apex Legends: uxdesign.cc; gamesradar.com; howtogeek.com (see exemplars.md).
