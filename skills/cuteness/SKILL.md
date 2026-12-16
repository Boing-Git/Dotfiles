---
name: cuteness
description: Makes a character, mascot, avatar, icon, small object or playful UI moment read as cute, from measured research: the baby schema (Kindchenschema) as numbers for characters (head-to-body ratio, eye size and placement, low features, round silhouettes, soft colour roles), curves, proportion, colour and lifelike motion for objects that must not get a face, the two kinds of cute (caring vs playful) and cute sound. Use it whenever the user asks for something cute, adorable, kawaii, chibi, huggable, sweet, soft or friendly-looking, asks why a mascot or character looks creepy, stiff, scary or "not cute", or builds or changes a mascot, pet, creature, face, reward chest, prize or playful screen in any UI (the dotfiles' Dial-E cookie, Puffy pufferfish and Droplet drop in shared/Mascot.qml, a game character or reward, a web mascot), even if the user only says "make it cuter". It decides proportions, face and motion character; how the mascot reacts to the UI belongs to lively-ux.
---

# Cuteness: the baby schema, as numbers

People find something cute when it shows the traits of an infant (Konrad Lorenz's Kindchenschema, 1943): a big head on a small body, big low eyes, a high forehead, round soft shapes and clumsy movement. These traits trigger a caretaking urge, and that urge is what "cute" is: changing only these traits in real baby photos changed both how cute adults rated them and how much they wanted to look after them (Glocker et al. 2009). Every trait below is one dial; cuteness comes from turning several at once, not one all the way.

The studies behind every number here, with links: `references/research.md`.

## Anatomy of a cute character

Five parts. Check all five; a character missing one reads as less cute, whatever the other four do.

| Part | What it needs | How to get it |
|---|---|---|
| **1 Form** | puffy shapes, rounded edges | a big round head on a small body; no corners or points (the dials and silhouette rows below) |
| **2 Face** | large eyes, **or** tiny, thin features | either big low eyes with catchlights, or the minimal style: tiny dot eyes and a small mouth, low and wide apart on a big plain face. Both leave a big forehead; never medium-sized features |
| **3 Motion** | a waddle or bounce, clumsy movements | bouncy steps, little feet that lift, hands that swing, a trip now and then (see Motion) |
| **4 Personality** | innocent, curious | shown in behaviour: looks where it's going, peeks at new things, tilts its head, is surprised. Never smug, mean or bored |
| **5 Texture** | fluffy, squishy | squashes when it lands or is touched, a soft highlight, fuzzy or soft edges where the style allows |

Part 3 needs something to move with. A bare head can bounce but can't waddle, so give it little hands and feet (step 6 of "How to work").

## First: a character or an object?

- **A character** (a mascot, pet, creature, avatar) already has a face: use the dials and the face rules below.
- **An object** (a chest, coin, button, card, icon): **never give it a face** unless the user asks for one. Eyes and a mouth turn a thing into a character, and that is the owner's decision, not a styling step (the aMAZEd owner rejected a face on the reward chest, 2026-12-16). Objects get cute the ways in "Cute without a face".

## How to work

1. **Look at the real thing first.** Render it at the size people see it, at rest and in each feeling or state. In the dotfiles: `shared/Mascot.qml` (`kind`: `"dial-e"`, `"puffy"`, `"droplet"`), test it in the rig, never on the live shell.
2. **Measure it against the table** below on a screenshot: head share of height, eye diameter vs head width, where the eye line sits, the smallest corner radius in the silhouette. Write the numbers down.
3. **Change the dial that's furthest off first**, one at a time, and look again. Proportion and eyes do most of the work; motion finishes it.
4. **Check that it still reads as itself.** A cookie stays a cookie, a pufferfish a pufferfish, a chest a chest. Cute is applied to the thing, never a different thing.
5. **Write the checked numbers in a comment** at the top of the drawing code, so the next change keeps them.
6. **Check it has the parts to be clumsy with.** Clumsy expressions are what make things cute: small hands that reach, short legs that struggle to walk, a body that wobbles. If the character has nothing to do that with, add the smallest parts that let it (stubby arms, nub feet) rather than more face.

## Which cute?

There are two kinds, and they do different things to people (Nenkov & Scott 2014). Pick one per moment.

| Kind | Looks like | What it does | Use it for |
|---|---|---|---|
| **Baby-schema cute** | infant proportions, big eyes, small and vulnerable | a caring, careful, focused mood: after cute photos people did a fine tweezer task 44% better, vs 12% after plain ones (Nittono et al. 2012) | a mascot you look after, a pet, a companion, a guide |
| **Whimsical cute** | playful, capricious, bouncy, bright | a fun, reward-seeking mood: people treat themselves more | rewards, celebrations, prizes, a results screen |

Whimsical cute pushes people to indulge, so keep it off purchase buttons, paywalls and anything that spends money; use it on rewards the player already earned.

## The dials (characters)

| Trait | Cute range | Why it works |
|---|---|---|
| Head share of total height | 30–50% (chibi). A body-only mascot (a cookie, a drop) is all head: then the face is what's measured | A big head on a small body reads as young and helpless. Over 50 years, Mickey Mouse's head grew from 43% to 48% of his body length (Gould 1979) |
| Limbs | short and stubby, ≤ 25% of height; feet rounder than long | Tiny limbs struggle, and struggling is endearing |
| Eye size | each eye 18–28% of head width; pupils ≥ 50% of the eye | Big eyes with big pupils read as innocent. Mickey's eyes grew from 27% to 42% of his head length |
| Eye spacing | gap between eyes ≈ one eye width or a little more | Wide-set eyes read as baby, close-set as sly |
| Eye line | at or below the head's vertical centre (45–60% down from the top) | A high forehead and low features copy an infant's skull |
| Mouth and nose | tiny: mouth ≤ 1/3 of the eye gap, just between or below the eyes | Small features keep the eyes dominant |
| Silhouette | circles, ovals, rounded rectangles; smallest radius ≥ 15% of the shape's size; no points, no hard corners | People like the curved version of an object more than the sharp one, and sharp contours light up the brain's threat centre (Bar & Neta 2006, 2007) |
| Cheeks | a soft blush or chub below and outside the eyes | Chubby cheeks are a strong baby cue |
| Colour | light and clean: bright pastels, or clear warm brights; soft cream with a dark brown also works; never dark, muddy, neon-on-black or black-and-red | Lighter and purer colours rate more kawaii (Ohkura's studies); aggressive colour reads as a warning |
| Surface | matte, fluffy or squishy; a soft highlight, not a hard specular | Touchable things feel safe; soft, furry textures rate more kawaii (Ohkura) |

### Colour in a themed UI

In a Material You shell there are no fixed pastels: pick soft **roles**. Body in a `*_container` role (primary_container, tertiary_container), face features in the matching `on_*_container`, a blush as that colour at 25–40% opacity. Containers are already low-chroma and follow every wallpaper. Never put the body in `primary` (too saturated) or `error`.

## Cute without a face (objects)

An object keeps its own form and gets cute from everything except a face:

- **Curves.** Round every corner (smallest radius ≥ 15% of the shape), dome what can be domed (a chest's lid, a button's top), and let flat faces bulge a little.
- **Chubby proportions.** Squat and wide beats tall and thin. A big top on a low base reads like a big head on a small body (a deep lid on a short box).
- **Small and plump.** Fewer, thicker details beat many fine ones; size is one of the measured kawaii attributes (Ohkura).
- **One soft motif** where a hard detail was: a heart for a lock, a round knob for a square bolt, a star for a rivet. One, not a pattern.
- **Bright, clean colour** with one soft highlight (the colour row above).
- **It moves as if alive.** Motion is what makes people see a thing as alive, and they call alive things cute: a Roomba was rated kawaii for its slow turns and for bouncing off things, not for its looks (Sugano et al. 2013), and robot cubes that only swayed together were called "cute" 20 times more often than anything else (Nakayama & Yamanaka 2016). Give it a landing squash, a slow breath, a wiggle or a beating heart when touched, a hop of joy, all on springs.

## Motion: clumsy, hesitant, bouncy

- **Anticipation and hesitation.** Before a move, a small wind-up (5–10% of the travel the other way, 80–120 ms) or a short pause, as if deciding.
- **Wobble and squash.** Landings squash (scaleY 0.85–0.9, scaleX to match so area stays ~1), then settle on an underdamped spring (damping ratio 0.4–0.6). The body jiggles after it stops; the face follows a beat late.
- **Bouncy steps.** Walking or running bobs up 4–8% of height per step, with a slight lean into the direction.
- **Head tilts.** Curiosity and confusion as an 8–15° tilt, done in 0.5–1 s (the speed at which a robot's tilt felt most kawaii, RO-MAN 2024), held, then back. A paw to the cheek during the tilt makes it cuter still.
- **A tiny struggle.** Reaching, lifting or climbing takes a try or two (a little short of the target, then success). Use it for rare moments only.
- **A trip when rushing.** A playable character that runs flat out can now and then tumble over its little feet and hop up again. In a game it must never cost the player: keep it short (≤ 0.5 s), rare (only after a long streak of fast steps, with a cooldown of 20 s or more, a small chance each step), never on the step that wins, and off the clock (the time spent down isn't counted). Input waits for it rather than being dropped: taps made while it's down are queued and played right after, a held key and a tap-to-walk path pause rather than cancel (dropped keys made an automated walker in the tests miss the exit; a fast player would too). aMAZEd: `maybeTrip` in js/03-game-flow.js.
- **Limbs that walk.** Each step lifts its foot and swings the opposite hand up a little (about 5% of the height, over 200 ms), alternating left and right.
- **Idle life.** Slow breathing (scale 1–3%, 3–4 s) and, on characters, blinks every 3–6 s at random. Without these, a cute thing reads as a sticker.

Size motion to frequency (lively-ux): something that happens on every keystroke gets the smallest bob; a big wobble or a struggle is for rare events. Under reduced motion every feeling still shows in shape, colour and face, but nothing bounces or travels.

## Sound

Cuteness works through every sense, not just looks: infants also attract through their sounds and behaviour (Kringelbach et al. 2016).

- **High, short and soft.** Higher-pitched sounds rate more kawaii (Ohkura). Small things make small, high sounds: a pop, a boop, a squeak, with soft onsets and no harsh noise.
- **Round words.** In names and sound words, lip and nasal sounds (m, p, b, w) and sonorants read cute; hard stops and hisses don't (a 2022 study of kawaii names).
- **Big moments sound bigger**, not harsher: add a note or a sparkle on top rather than a low boom.

## Cute UI (not a character)

A playful screen (a reward, results, a celebration) can be cute without any mascot on it:

- **Rounder shapes than the rest of the app**, on that screen only: pill buttons, fully rounded cards and chips.
- **Things arrive on springs** with a small overshoot; numbers count up; one burst of confetti or sparkles, not a constant rain.
- **Few, warm words.** One short cheer and the numbers; no paragraphs, no rules, no footnotes. Cute screens say less.
- **The mascot carries the feeling**; the UI around it stays calm so it stands out.

## Pitfalls

- **One dial maxed, the rest default.** Huge eyes on a realistic, angular body looks uncanny, not cute. Turn several dials together.
- **Eyes too high.** The most common reason a face looks adult or scary: move the eye line down before enlarging anything.
- **Pupils too small, or no highlight.** Small pupils read as staring. Add one small white catchlight, upper side, the same side on both eyes.
- **A face on an object.** See "First: a character or an object?". Make it cute with shape and motion instead.
- **Sharp spikes on a "soft" character.** Puffy's spikes must have rounded tips and come out only when it puffs; at rest the outline is round.
- **Cute everywhere.** Cuteness belongs to the mascot and playful moments, not to dense settings lists or error messages about lost data.
- **Cute on a money decision.** Whimsical cute makes people indulge; keep it away from anything that charges them.
- **Bounce on colour.** Springs with overshoot are for position, scale and shape; colour and opacity change without overshoot.
- **One audience's cute.** Which face reads cutest differs between cultures (Israeli and Japanese raters picked different avatars as cutest, Lieber-Milo et al. 2025). When it matters, check with the real audience.

## Hand-overs

- How it reacts to typing, wrong answers, dragging, sleep: **lively-ux**.
- Its M3 shapes (cookie, puffy, sunny…) and springs: **m3e-ui** (`m3shapes.js`, never hand-drawn polygons).
- Whether a new trait fits the shell's language: **ux-expert**.
- Reward ceremonies, chests and results screens as a whole: **game-expert**.
