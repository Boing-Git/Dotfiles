# Level design expert

Use this hat when the question is about **the space the player moves through**: a level, a
maze, a puzzle, a world map, a difficulty curve, procedural generation, where things are placed,
why a level feels unfair, samey, too easy or confusing.

## Contents
1. The level designer's questions
2. Principles (with the game each is best seen in)
3. Difficulty: measure it, don't guess
4. Mazes and grid puzzles specifically
5. Procedural levels
6. 20 reference games for level design
7. Level review checklist
8. Sources

---

## 1. The level designer's questions

Ask these of every level, in order. Most bad levels fail an early one.

1. **What is this level's one idea?** One new thing (a mechanic, a twist, a combination) per level. If you can't say it in a sentence, the level is either filler or doing too much.
2. **Where does the player learn it safely?** The first meeting with an idea must be survivable and readable, ideally impossible to miss.
3. **Where is it tested?** Once learned, the idea is used under some pressure (time, space, a second idea).
4. **What is the twist?** The last part turns the idea around (kishōtenketsu's "ten").
5. **Can the player read the space?** Where am I, where can I go, where is the goal (or at least which way), what is dangerous?
6. **What does failing cost?** Seconds (retry instantly) or minutes (replay what you already beat)? Cost must match the game's mood.
7. **What is the reward for mastery?** A par, a star, a secret, a shortcut, a faster route that exists for experts.

## 2. Principles

**Teach, test, twist (kishōtenketsu).** Introduce → develop → twist → conclude. *Super Mario 3D World* builds nearly every level as four beats around one gimmick: meet it safely, use it, see it flipped, finish with a flourish. Best for: short levels with one mechanic each.

**Teach without words.** *Super Mario Bros.* 1-1: the first Goomba walks at you on flat ground with room to jump; the first ? block sits where you'll bump it by accident. *Portal* isolates each new rule in its own small test chamber before combining. The player should discover the rule, not read it.

**One screen, one idea.** *Celeste* chapters are made of single-screen rooms, each a short sentence in the chapter's language; a death costs one screen, so hard rooms stay fun. *Inside* and *Limbo* do the same for puzzles: each set-piece is one problem.

**Sawtooth difficulty.** Difficulty rises inside a world and drops at the start of the next one, so a new idea is always met at low pressure. A straight ramp exhausts; a flat line bores.

**Readable space (wayfinding).** Landmarks, sightlines, light and contrast lead the eye. *Journey* puts the mountain on every horizon. *Breath of the Wild* uses the "triangle rule": hills hide the next point of interest until you crest them. In a maze, landmarks at junctions let players navigate by memory ("left at the fountain") instead of counting.

**Locks and keys.** *Zelda* dungeons: see the locked door before you find the key, so the key is a plan, not a surprise. Any gate is best when the player has seen what's behind it.

**Loops and shortcuts.** *Dark Souls*: after a long route, a door that opens back to the start. The world folds in on itself, the player feels clever and failure gets cheaper as they progress.

**Knowledge gates.** *Outer Wilds*, *The Witness*, *Return of the Obra Dinn*: the only thing that unlocks progress is understanding. The best possible "level-up" is the player's own.

**Readable threats.** *Pac-Man*: each ghost has a personality (chaser, ambusher, flanker, wanderer) the player can learn; the maze is fully visible; danger is legible. A threat the player can't read is unfair, not hard.

**Optional depth.** Par times, three stars, secret rooms, a hard B-side (*Celeste*). Casual players finish; experts have a reason to replay. Never gate the main path behind optional mastery.

**Respect the player's time.** Checkpoints, instant retry, skippable intros, no forced backtracking through cleared space unless the backtrack is the point.

## 3. Difficulty: measure it, don't guess

Designers can't feel their own difficulty: they know the answer. Measure it.

- **Bot playtests.** Write a simple bot that plays like a player (limited sight, memory, a little noise), run each level many times and record effort (time, steps, deaths) against the best possible. Rank levels by measured effort and fix the curve with data. *aMAZEd* tuned its 50 levels this way: steps the bot took ÷ the shortest route, targeted at `1.3 + 0.3·world + 0.1·index`.
- **Seed selection.** For procedural levels, generate many candidates per slot and keep the one whose measured difficulty is closest to the target. The same rules can produce trivial and brutal levels.
- **Telemetry.** Where do players quit? Which level has the most retries? A retry spike with no quit spike is a good hard level; a quit spike is a wall.
- **The five-player test.** Watch five new players without helping. Write down every hesitation. Three players stuck in the same spot is a design problem, not a player problem.

## 4. Mazes and grid puzzles specifically

- **Corridor width and corners.** For touch and young players, paths 2.5–3× the character's width, rounded corners, and a "corner nudge" (slide into an opening if slightly off-centre). Snagging on a corner reads as the game being broken.
- **Dead ends are the content.** A dead end should be short (cheap to learn from), visible as one when the player reaches it, and occasionally rewarded (a power-up, a note). Long dead ends feel like punishment.
- **Breadcrumbs.** A fading trail or footprints shows where you've been. Without memory aids, mazes reward note-taking, not thinking.
- **Fog and reveal.** Limited sight is what makes a maze a maze; the reveal radius is the difficulty knob. Vary it per level (one of the cheapest twists available).
- **Goal knowledge.** Knowing where the exit is vs. not knowing changes the genre (pathfinding vs. exploration). Make it a deliberate per-level choice and say which on screen.
- **Placement fairness.** A map or compass next to the start trivialises the level; a key behind the exit's own dead end is cruel. Place helpers at measured distances along the route, and re-measure difficulty whenever placement rules change.
- **Braiding.** Perfect mazes (one route) and braided mazes (loops) feel very different. Loops forgive mistakes and allow speedrunning lines; perfect mazes reward memory.

## 5. Procedural levels

- **Hand-made chunks, procedural order** (*Spelunky*, *Dead Cells*): designers make rooms; the generator stitches them with a guaranteed path. Best of both: authored moments, endless variety.
- **Guarantee the critical path first**, then decorate. Validate every generated level (solvable, within difficulty band, no softlocks) before the player sees it.
- **Seeds are content.** A fixed seed makes a level shareable, comparable (daily challenges) and tunable.
- **Visible choice on the map** (*Slay the Spire*): show the branches ahead so routing is a decision, not luck.

## 6. 20 reference games for level design

Use them for the principle, never as "make it like X".

| Game | What to learn |
|---|---|
| Super Mario Bros. (1-1) | Teaching by placement; the safe first encounter. |
| Super Mario 3D World | Kishōtenketsu: one gimmick per level, four beats. |
| Portal | Isolate a rule, then combine; chambers as sentences. |
| Celeste | One screen, one idea; instant retry; optional B-sides and strawberries. |
| Baba Is You | The rules are the level; each level is one insight. |
| Stephen's Sausage Roll | Tiny levels with enormous depth; no filler. |
| Snakebird | Brutal but fair: everything is visible, nothing is random. |
| The Witness | Environmental teaching; puzzle language learned without text. |
| Monument Valley | Short, beautiful, one illusion per level; a gentle curve. |
| Captain Toad: Treasure Tracker | Diorama levels you rotate; reading a space from all sides. |
| Lara Croft GO / Hitman GO | Turn-based grids; enemy rules as readable puzzles. |
| Pac-Man | A fully visible maze, readable threats, escalating speed. |
| The Legend of Zelda (dungeons) | See the lock before the key; the dungeon item as the theme. |
| Dark Souls | Interconnected shortcuts; the world folds back on itself. |
| Hollow Knight | Getting lost on purpose; maps earned, landmarks everywhere. |
| Outer Wilds | Knowledge as the only key; a world on a clock. |
| Spelunky | Procedural rooms with a guaranteed route; mastery through systems. |
| Slay the Spire | A branching map shown ahead: routing is a choice. |
| Cut the Rope / Angry Birds | Three-star par per level: replay for mastery, never required. |
| Candy Crush Saga | A saga map that shows progress; also a caution: deliberate difficulty walls to sell boosters. |

## 7. Level review checklist

For each level (or a sample of a procedural generator's output):

- [ ] I can state its one idea in a sentence.
- [ ] The idea is met safely before it is tested.
- [ ] A first-time player can tell where they can go and roughly where the goal is (or knows that finding it is the point).
- [ ] Failure costs less than 30 seconds of replay (or the genre's norm).
- [ ] Its measured difficulty sits on the intended curve (bot/telemetry, not feel).
- [ ] Helpers and rewards are placed fairly (not trivialising, not cruel).
- [ ] There is something for an expert (par, star, secret, faster line).
- [ ] It looks different from its neighbours (palette, shape, light, twist), so the player feels they went somewhere.

## 8. Sources

- Koichi Hayashida on kishōtenketsu in Super Mario 3D World (GDC/Gamasutra interviews, 2012–2014).
- Shigeru Miyamoto on World 1-1 (Eurogamer "Iwata Asks"/interviews; Extra Credits analysis).
- Valve's Portal developer commentary (2007).
- Matt Thorson & Noel Berry, Celeste level design talks and postmortems (2018).
- Hidetaka Miyazaki interviews on Dark Souls' interconnected world.
- Hidemaro Fujibayashi, "Change and Constant: Breathing Life into a Massive Open World", GDC 2017 (the triangle rule).
- Derek Yu, *Spelunky* (Boss Fight Books, 2016) on procedural level generation.
- Toru Iwatani on Pac-Man's ghost behaviours (interviews; *Pac-Man Dossier* by Jamey Pittman).
- Celia Hodent, *The Gamer's Brain* (2017) on signs, feedback and cognitive load in space.
