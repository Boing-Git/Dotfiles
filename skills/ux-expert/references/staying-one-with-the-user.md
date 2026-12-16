# Staying one with the user: what wears out over time, and the fix

Read this when the user asks what will get annoying, tiring or hard with daily use, why a UI they liked now gets in the way, or how to make it feel like an extension of the hand. Also run the short version of it on every new idea (the day-300 test).

## What "one with the user" means

The UI disappears: the hand does the thing before the eye checks. That state is built from five things, and each one erodes in its own way.

| Quality | The user feels | It erodes when |
|---|---|---|
| **Stable** | "It is where I left it" | Order, position or identity shifts with content or with clever sorting |
| **Fast** | "It keeps up with me" | Animation, growth or loading gates the input |
| **Calm** | "It doesn't ask for attention" | Bounce, sound and hints fire as often on day 300 as on day 1 |
| **Adaptive** | "It grew with me" | New habits need a file edit, a restart or a redesign |
| **Trusted** | "It never surprises me" | It opens by accident, loses state, or shows a value that isn't true |

The root cause is almost always the same: **the design was tuned on first use, and first use and daily use want opposite things.** First use wants to be shown, slowed down and delighted. Daily use wants to be out of the way. A premium UI changes gear between the two.

## The wear catalogue

For each: what happens, the early sign, how to check, and the fix. Check the code for each before claiming it; report only what is really there.

### 1. Novelty decay
The bounce, the morph, the sound that delighted on day 1 is noise by day 100, because it plays in full on the most frequent actions.
- **Early sign**: the user starts opening things by keybind to skip the motion, or turns the sound off.
- **Check**: which spring and which sound play on the three most frequent actions? Are they the same ones used for rare moments?
- **Fix**: spend expressiveness by frequency. Frequent actions (open, close, step) get the standard or fast spring and little or no overshoot; rare ones (a drop that lands, a first connection, an error) keep the expressive one. Sound gets quieter or sparser as the rate goes up.

### 2. The wait tax
Anything the user must wait for before acting: content that only appears when a container finishes growing, clicks ignored during a transition, keys dropped while opening. 300 ms is charming once and is five minutes a month at twenty uses a day.
- **Early sign**: double clicks, typing before the thing is ready, "it ate my first letter".
- **Check**: search for guards that ignore input until an animation ends; time from trigger to first usable frame.
- **Fix**: input never waits for motion. Buffer keys from the moment of the trigger; accept clicks as soon as the target is where it will be; let content come in with the container, not after it. A repeat open within a few seconds can skip to a faster spring.

### 3. Broken muscle memory
The hand learns "three notches left". Anything that moves targets breaks that: alphabetical lists that shift when something is installed, most-used sorting that reorders under the hand, shapes or colours assigned by index.
- **Early sign**: overshooting, looking instead of reaching.
- **Check**: what decides order, start position and identity (shape, colour)? Does any of it depend on index or on the size of the list?
- **Fix**: positions and identities are stable and belong to the user. Identity comes from the thing's id (hash it), never its index. Adaptation lives in one marked place (a "recent" zone, a start position), never in the main order. The user's own arrangement always wins.

### 4. Accidental activation
Hot zones, hover-to-open and edge gestures fire when the user meant something else: throwing the mouse to a corner to close a window, a game, a video, a drag passing through.
- **Early sign**: the user learns to steer round a region of their own screen.
- **Check**: what opens on hover alone? What happens under a fullscreen window, during a drag from another app, on a fast pass-through?
- **Fix**: require intent. Dwell or a click rather than a pass; ignore entries above a speed; go quiet under fullscreen windows; a peek costs nothing but an open is a decision.

### 5. State loss
The mouse slips off and the thing closes; a reload forgets what was selected; a half-typed search is gone.
- **Early sign**: the user slows down and moves carefully inside the UI.
- **Check**: every auto-close path and its grace time; what is restored on reopen and after a reload.
- **Fix**: forgive slips (grace time, a safe travel corridor between parts), and resume where the user left off if they come back within a short time. Reloads restore selection.

### 6. Forgotten gestures
Rare gestures decay. Hints shown twice on day 1 are gone by the time the gesture is needed in month 3.
- **Early sign**: the user asks "how did I do that again?", or does the long way round.
- **Check**: is there a place inside the UI to re-learn? Does each gesture have a visible equivalent? Are the hints switched off?
- **Fix**: a re-learn place inside the UI (not a terminal command); a visible path for every gesture; a hint that comes back once after long disuse of a gesture, not on a counter that runs out.

### 7. Crowding
Every good idea claims a slot. After a year every corner, ring and menu is full; finding anything takes longer and accidental opens rise.
- **Early sign**: scrolling to reach things that used to be visible; features the user forgot exist.
- **Check**: how many items fit in view at each level; how many places are left; where the last three features went.
- **Fix**: a budget per level, written down. A new feature nests inside an existing thing before it earns its own place; a place is earned by daily use. One in, one out. Let the user hide what they don't use.

### 8. Tuning friction
Taste and hardware change. If changing a feel means editing a file and waiting for a reload, the user stops tuning and starts tolerating.
- **Early sign**: "I've been meaning to change that".
- **Check**: where do the five most-touched feel settings live? What does changing one cost?
- **Fix**: the few settings that are about feel (speed, bounce, sound, size) are reachable inside the UI with a live preview, or as two or three named presets. Everything else can stay in a file.

### 9. Sensory fatigue
Sound at the same level at midnight and noon; colours from a wallpaper that happen to make the selected state invisible; brightness of a surface in a dark room.
- **Check**: is sound aware of what is playing, of the time, of a call? Is there a contrast floor between the selected and unselected state at any hue?
- **Fix**: quiet by context (while media plays, at night, in a call); a minimum contrast enforced on role pairs, tested at three hues plus one near-grey wallpaper.

### 10. Context blindness
The same behaviour while gaming, presenting, on battery, on a second screen or a different resolution.
- **Check**: fullscreen, multi-screen, scale factor, low power. What happens to each surface?
- **Fix**: a few modes that change behaviour, not looks: quiet (no hot zones, no pop-ups), low power (no continuous animation), and the UI present on every screen or deliberately on one.

### 11. Trust erosion
Two parts show different values for the same thing; a slow backend makes a control lag the hand; a failure is silent.
- **Check**: every value shown in two places has one source; slow actions show progress on the thing that was touched; failures appear on it too.
- **Fix**: one source of truth per value; the control follows the hand at once and reconciles after; an error is a state of the item, not a log line.

### 12. Maintenance drag
The builder is a user too. When each new idea costs more than the last (one huge file, numbers in the code, every layout hand-tuned per position), the UI stops changing, and a UI that stops changing stops fitting.
- **Early sign**: ideas pile up unbuilt.
- **Check**: file sizes, magic numbers, how many places must change to add one item, whether there is a quick way to see a surface in every position.
- **Fix**: settings out of the code, shared parts over copies, a one-command way to cycle a surface through every position and state, and a rule that an idea which needs a new primitive waits until two ideas need it.

## The three-day test

Walk each surface through three days:

- **Day 1**: can they find it and does it reward them?
- **Day 30**: is it as fast as their hand? Does anything still explain itself that no longer needs to?
- **Day 300**: what has grown, shifted or filled up? What do they route around?

A surface that only passes day 1 is a demo.

## Output: longevity review

```
# Longevity review: <surface>

## Still one with the user (what will hold up)
## What will wear, ranked by how soon it bites
For each: **Quality at risk** · what happens over time · evidence (file:line / setting) · the fix · logic or look (who does it)
## Guards for new ideas
The two or three rules to hold every future addition to.
```

Rank by how soon and how often it bites, not by how big the fix is. Say plainly when something is fine; a list of twelve invented problems is worse than four real ones.
