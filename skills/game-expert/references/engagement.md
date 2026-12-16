# Engagement: motivation, rewards, flow, onboarding, retention

## Motivation (Self-Determination Theory, via Hodent)

Intrinsic motivation is driven by three needs. Check how the game feeds each:
- **Competence**: the player feels they're getting better. Show progression *and reference points* so growth is visible (personal bests, times vs. last attempt, "you beat the level that beat you 3 times").
- **Autonomy**: the player feels in control and has meaningful choices: route choices, power-up trade-offs, which mode to play, cosmetic self-expression. Responsive controls are part of autonomy.
- **Relatedness**: connection to others: leaderboards, shared challenges, daily seeds everyone plays, co-op, sharing results.

Also: **sense of progression** (bars, maps, unlock trees, level counts), **self-expression** (cosmetics, naming, styles), **cooperation/competition**.

## Rewards

- **Introduce the goal before the reward.** A reward the player doesn't understand is noise, or worse, anxiety. Say what the thing does before handing it over.
- **Rewards should be means, not ends.** The best reward unlocks a next goal (a new ability that opens new routes) rather than just being a number.
- **Mastery-tied rewards beat completion-only rewards.** "3 stars for finishing under 30 s" signals competence; "a coin for finishing" doesn't.
- **Schedules:** continuous reward (every action) teaches and builds feel; variable-ratio reward (sometimes) sustains engagement; fixed-interval (daily) brings people back but must be followed by new reasons to stay.
- **Avoid reward dead ends**: what happens after max level / all stars? Endless modes, daily challenges, harder variants, leaderboards.
- **Present rewards with ceremony** proportional to their value (see results-screen notes in `usability-and-hud.md` and juice in `game-feel.md`).

## Game flow and difficulty

- **Sawtooth difficulty**: rising challenge with regular dips. Introduce a new mechanic in an easy setting, test it, combine it, then give a breather level that lets the player feel powerful before the next spike. A straight-line ramp feels neither challenging nor rewarding.
- **Stress in moderation**: a little pressure (timers, threats) focuses attention; too much breaks performance. New skills get practised in low-risk situations first.
- **Short-session games**: a run should be over fast enough that retrying is a reflex. The "one more try" loop = fast failure + instant retry + visible near-miss + a goal just out of reach.
- **Near-miss visibility**: show how close they got ("2 tiles from the exit", "0.4 s off your best"). Near-misses are strongly motivating.
- **Fail forward**: failure should teach something (show what killed you, where you were going) and ideally give something (progress, unlock currency, knowledge).
- **Difficulty options / assists**: let players tune or bypass. Adaptive difficulty (quiet help after repeated failure) keeps casual players in.
- **Surprise**: occasional unexpected events (a rare variant, a hidden thing) sustain attention, but fair surprise, not cheap deaths.

## Onboarding / FTUE

FTUE = first 60 seconds and first 15 minutes. Onboarding = the first sessions/days. Churn is highest here; D1 retention for free games is often only 20–40%.

- **Fun within seconds.** Teach the core control in under ~10 seconds, by doing, not reading. The first level *is* the tutorial.
- **One thing at a time.** Introduce one mechanic, let the player use it several times, then add the next. Portal-style: each room teaches one idea, then tests it.
- **Teach in context, at the moment of need** (contextual tutorials performed best in a 45k-player study). Show the hint when the player first meets the thing, not in a wall of text at the start.
- **Show, don't tell**: ghost hands, arrows, highlighted targets, level layouts that funnel toward the right action. Text is the last resort; keep it to a few words.
- **Fast first win** and a clear short-term goal, plus a glimpse of what's ahead (locked items, later worlds): the "promise moment".
- **Experience before explanation**: let players encounter a situation before giving the ability that solves it, so they understand why it matters.
- **Skippable** for returning players; never block a veteran behind a beginner script.
- **Reinforce later**: one-time teaching often doesn't stick; resurface hints when players repeatedly struggle.
- **Watch real players** at their first minute. Note where they hesitate. Iterate on the first minute more than anywhere else.

## Retention and ethics

- Good reasons to return: unfinished goals (open loops), daily seeds/challenges, social comparison, new content, mastery.
- **No dark patterns**: no punishing absence, no FOMO pressure, no guilt-trip copy, no obfuscated paid currencies. They erode trust and are increasingly regulated.
- **Metrics worth tracking** if the game has analytics: tutorial completion, first-level completion, time to first failure, retry rate after first failure, D1/D7 retention, where sessions end.
