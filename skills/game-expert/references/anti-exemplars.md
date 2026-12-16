# Cautionary games: 20 documented failures and what they teach

Use this file to calibrate the *bottom* of the 0–4 scale and to name what a problem resembles. These are not "bad games"; several are good games with one documented failure, and many were fixed. What matters is the **pattern**: when the game under review shows the same shape, you have a named principle and, often, a documented fix that worked.

Rules for using this file:
- Cite the pattern, never "this is like Superman 64". The comparison is a shortcut for *you*; the developer needs the principle and the fix.
- A match to a pattern is evidence for a **hypothesis**, not an observation. Label it that way unless you saw the failure happen.
- Where a fix is documented, it doubles as a verified solution: say what the fix was and what it changed.

## Contents
1. Failure patterns at a glance (match the game under review against these)
2. The 20 games
   - A. Controls and platform (A1–A4)
   - B. Information and clarity (B1–B6)
   - C. Workload, flow and recovery (C1–C5)
   - D. Motivation, trust and monetisation (D1–D6)
3. Redemptions: what the fix looked like
4. Sources

**Legend:** † = widely reported, not from a listed source; state it as common knowledge, not as documented fact.

---

## 1. Failure patterns at a glance

| Pattern | Pillar broken | Entry | Ask of the game under review |
|---|---|---|---|
| The core verb is unreadable or unreliable | Signs & feedback, Emotion | A1 Superman 64 | Can a new player tell, within one attempt, whether their main action worked and why? |
| Attention split across two places for one action | Minimum workload, Consistency | A2 Star Fox Zero | Does any task make the player look in two places at once (two screens, HUD corner + action)? |
| Mandatory input scheme nobody can opt out of | Flexibility | A2, A3 | Is there exactly one way to perform a core action? Can it be remapped or replaced? |
| UI designed for another platform/input | Form follows function, Flexibility | A4 Skyrim PC | Are hit areas, list lengths and prompts right for *this* input and viewing distance? |
| A label that doesn't predict the result | Clarity, Error prevention | B1 Fallout 4 dialogue | Does every button, option or icon tell the player what will actually happen? |
| Meaning kept outside the game | Clarity, Motivation | B2 Destiny Grimoire | Is any explanation (rules, story, stats) only available on a website, wiki or help page? |
| Reward not readable when earned | Signs & feedback, Motivation | B3 Anthem | At the moment of a reward, can the player see what it is and why it matters? |
| A readout players rely on was removed or hidden | Signs & feedback, Clarity | B4 Battlefield 2042, B6 Pokémon Go | Can players see how they're doing, who is who, and how far the goal is, at all times? |
| Text and HUD unreadable at the real viewing distance/size | Clarity, Flexibility | B5 Cyberpunk 2077 | Was the UI tested on the smallest target screen at the real distance? Can text be scaled? |
| A broken signifier left in place | Signs & feedback | B6 Pokémon Go | Is any indicator showing stale or wrong information? Wrong is worse than absent. |
| Re-teaching what the player already knows | Minimum workload | C1 Skyward Sword | Does any explanation, tooltip or popup repeat after the player has demonstrated the skill? |
| A tutorial that lasts for hours | Game flow, Motivation (autonomy) | C2 Final Fantasy XIII | How long before the player has the whole core loop and a real choice? |
| Style that slows the common action | Form follows function, Minimum workload | C3 Fable III Sanctuary | Is any menu slower than a plain list would be? How many seconds to the top 5 actions? |
| A save or progress system that can destroy progress silently | Error prevention & recovery | C4 Dead Rising | Can a player lose progress without an explicit, understood choice? |
| Loading between intent and action | Minimum workload, Game flow | C5 Sonic '06 | How many seconds between "I want to do X" and doing it, including loads, fades and dialogs? |
| Progress bought instead of earned | Motivation, trust | D1 Battlefront II, D6 Artifact | Can money shorten the path that play is supposed to be? |
| The optimal path bypasses play | Motivation | D2 Diablo III RMAH | Is the most efficient way to progress something other than playing the game? |
| Play gated by timers | Motivation, trust | D3 Dungeon Keeper mobile | Does the game ever tell the player to stop and wait (or pay)? |
| Progress that ignores how well you played | Motivation | D4 Halo Infinite launch | Does a good match, run or level earn visibly more than a bad one? |
| No visible hook or difference in the first session | Motivation, Clarity | D5 Concord | After one session, can a player say what this game offers that the alternatives don't? |

---

## 2. The 20 games

Each entry: what went wrong · pillar(s) · what it cost · what fixed it (if anything) · the lesson.

### A. Controls and platform

**A1. Superman: The New Superman Adventures, "Superman 64"** (Titus, 1999) · action
- What went wrong: flight, the core verb, was imprecise and slow to respond; the opening task is flying through rings in a green "Kryptonite fog" that hid the short draw distance; objectives were unexplained; collision and camera were unreliable.
- Pillars: Signs & feedback (the main action gives no trustworthy response), Clarity, Emotion.
- Cost: routinely listed among the worst-reviewed games ever; the developers later said licence restrictions forced many changes late †.
- Fixed: never.
- Lesson: no tutorial, story or licence saves a game whose main action the player can't read. Test the core verb alone, in an empty room, before anything else.

**A2. Star Fox Zero** (Nintendo / PlatinumGames, 2016) · shooter
- What went wrong: aiming used the GamePad's motion sensors and its screen showed a cockpit view, while the TV showed the third-person view. Players had to look at two screens to shoot one target, and the motion aiming could not be fully disabled at launch.
- Pillars: Minimum workload, Consistency, Flexibility.
- Cost: reviews centred on the controls rather than the game; it sold the worst of any Star Fox title †.
- Fixed: a post-launch update let players reduce motion aiming †, but not remove the split-screen design.
- Lesson: one action, one place to look. A control scheme that needs the player to retrain their eyes must be optional.

**A3. Steel Battalion: Heavy Armor** (Capcom / FromSoftware, 2012) · mech sim
- What went wrong: Kinect-only cockpit interactions (pulling levers, flicking switches) were misread so often that routine actions failed at random; the game had no reliable fallback to buttons.
- Pillars: Signs & feedback (feedback is meaningless if the input is unreliable), Flexibility.
- Cost: among the lowest-scoring major releases of its year †.
- Fixed: never.
- Lesson: an input the player can't trust poisons every pillar above it. Reliability of the primary input is a precondition for any feel or feedback work.

**A4. The Elder Scrolls V: Skyrim, PC interface** (Bethesda, 2011) · RPG
- What went wrong: the inventory and menus were designed for a gamepad on a TV: long single-column lists, large spacing, few items visible, no sorting or filtering, imprecise mouse hit areas. On PC they were slow to navigate and easy to mis-click.
- Pillars: Form follows function, Flexibility, Minimum workload.
- Cost: the community mod SkyUI (released within weeks of launch) became near-standard on PC, with millions of downloads †.
- Fixed: by modders, not the developer; later Bethesda games kept the same shape of UI †.
- Lesson: design the UI per input device and viewing distance. A port of the layout is not a port of the UX. Check mouse hit areas, list density and sorting on PC; thumb reach and glyphs on touch.

### B. Information and clarity

**B1. Fallout 4 dialogue wheel** (Bethesda, 2015) · RPG
- What went wrong: dialogue choices were shown as one- or two-word paraphrases ("Sarcastic", "Yes", "No", "Question") that often did not match what the character then said; players picked a line and got a different tone or outcome.
- Pillars: Clarity, Error prevention.
- Cost: a widely used mod ("Full Dialogue Interface") replaced the paraphrases with the actual lines; the system was dropped in Bethesda's next games †.
- Fixed: by modders; Starfield returned to full-sentence options †.
- Lesson: a label must predict the result. If a button's text is shorter than its consequence, the player is guessing. Applies to icons, power-up names and menu entries, not just dialogue.

**B2. Destiny, Grimoire cards** (Bungie, 2014) · shooter
- What went wrong: the game's story and lore lived in "Grimoire cards" readable only on Bungie's website and app; in-game, characters said lines like "I don't have time to explain why I don't have time to explain." Players couldn't tell why they were doing anything.
- Pillars: Clarity, Motivation (meaning), Game flow.
- Cost: the story was the most repeated criticism at launch; the line became a meme.
- Fixed: *The Taken King* (2015) rebuilt the story presentation around characters and in-game cutscenes; Destiny 2 moved lore in-game.
- Lesson: if an explanation lives outside the game, it does not exist for most players. Rules, stats and story must be reachable from the screen where they matter.

**B3. Anthem** (BioWare / EA, 2019) · looter shooter
- What went wrong: loading screens between the hub, the mission, the loot screen and the inventory; loot picked up in a mission showed no stats until the player returned to base; damage numbers and item effects were opaque; there was little to do after the campaign.
- Pillars: Signs & feedback (the reward isn't readable when earned), Minimum workload, Motivation.
- Cost: the player base collapsed within months; the planned "Anthem Next" rework was cancelled in February 2021.
- Fixed: never (the rework was cancelled).
- Lesson: the reward must be readable at the moment it's earned, and the path from "I want to play" to playing must be short. Every load screen between intent and action is a place players leave.

**B4. Battlefield 2042** (DICE / EA, 2021) · shooter
- What went wrong: launched without a scoreboard, so players couldn't see how they or their team were doing; the class system was replaced by named "specialists", so a silhouette no longer told you a role, and both teams could field identical characters, breaking friend/foe readability; maps were too large for the player count.
- Pillars: Signs & feedback, Clarity, Consistency.
- Cost: one of the lowest user ratings on Steam at the time; a petition for refunds †.
- Fixed: a scoreboard was added in Update 3.3 (March 2022); the class system returned in Season 3 (February 2023); maps were reworked.
- Lesson: don't remove the readouts players use to judge themselves and each other. Role, team and progress must be readable from silhouette and colour at combat distance.

**B5. Cyberpunk 2077, text and HUD at launch** (CD Projekt Red, 2020) · RPG
- What went wrong: beyond the well-known bugs, HUD text, subtitles and menu text were too small to read on a TV from the sofa, and the HUD was dense with markers and notifications; there was no text-size setting at launch.
- Pillars: Clarity, Flexibility & accessibility.
- Cost: added to an already damaging launch; the game was pulled from the PlayStation Store for six months for other reasons †.
- Fixed: later patches added text scaling and more HUD toggles †; the 2.0 update reworked the UI.
- Lesson: test every screen on the smallest target display at its real distance, and ship a text-size setting. On the web, that means the smallest supported phone and a font-size floor.

**B6. Pokémon Go, the "three-step" tracker** (Niantic, 2016) · AR mobile
- What went wrong: the "Nearby" panel showed footprints meant to indicate distance to each Pokémon; a bug froze every entry at three footprints, so the indicator was always wrong. Rather than fix it quickly, Niantic removed the tracker entirely (30 July 2016) and shut down third-party trackers, leaving players with no distance information at all and no explanation in-game.
- Pillars: Signs & feedback (a broken signifier, then a missing one), Clarity.
- Cost: a steep drop in daily players over the following weeks (widely reported) †; a wave of one-star reviews †.
- Fixed: a new "Sightings"/nearby system rolled out from late 2016 †.
- Lesson: a wrong indicator is worse than none, and none is worse than a working one. If you can't fix it, say so in the game; never leave a signifier that lies.

### C. Workload, flow and recovery

**C1. The Legend of Zelda: Skyward Sword** (Nintendo, 2011) · adventure
- What went wrong: the companion Fi interrupted play to state the obvious, including low-battery and low-health warnings and hints the player hadn't asked for; every collectible item showed its full description again the first time it was picked up in *each play session*; Wii MotionPlus controls needed recalibration and had no button alternative.
- Pillars: Minimum workload, Flexibility.
- Cost: the most repeated criticism of an otherwise acclaimed game; the HD remaster's feature list is essentially a confession.
- Fixed: Skyward Sword HD (2021) made Fi's help optional, stopped repeated item descriptions, added button controls, made tutorial messages skippable, and let the player speed up dialogue.
- Lesson: never re-teach what the player has already demonstrated. Track what they've seen and done; show a hint once, then only on request. The HD patch notes are a checklist for your own game.

**C2. Final Fantasy XIII** (Square Enix, 2009/2010) · JRPG
- What went wrong: the game withheld party choice, open areas, side content and even parts of the battle system for roughly 20 hours of linear corridors, calling it a tutorial; story context was pushed into a text "Datalog" instead of being shown.
- Pillars: Game flow, Motivation (autonomy), Clarity.
- Cost: "it gets good after 20 hours" became its reputation; the director acknowledged the linearity in interviews †.
- Fixed: the sequels opened up earlier †.
- Lesson: a tutorial is not a phase of the game; it's the first few minutes of each system. Hold one thing back at a time, not everything at once, and give players a real choice within the first session.

**C3. Fable III, the Sanctuary** (Lionhead, 2010) · action RPG
- What went wrong: all menus (map, inventory, clothing, weapons, quests) were replaced by a 3D room the player walked around with a butler narrating. Every common action, checking the map or changing a weapon, took a load, a walk and a camera move.
- Pillars: Form follows function (style over speed), Minimum workload.
- Cost: reviews singled it out; the next Fable games returned to menus †.
- Fixed: never, within the game.
- Lesson: a diegetic or stylised menu has to be *at least as fast* as the plain list it replaces, or it loses on every visit after the first. Measure the seconds to the five most common actions.

**C4. Dead Rising** (Capcom, 2006) · action
- What went wrong: a single save slot, saves that overwrite, a 72-hour real-time clock that kept running, and a structure in which "save and restart with your levels" was the intended recovery, but nothing in the game explained it. Players lost hours to a bad save or to missing a timed mission.
- Pillars: Error prevention & recovery, Clarity.
- Cost: a common reason cited for abandoning the game †; the one-save design was a running complaint across the series.
- Fixed: later entries added more save slots and clearer timers †.
- Lesson: never let a save system destroy progress without an explicit, understood choice. If your recovery model is unusual (restart with progress, permadeath), explain it before the first loss, not after.

**C5. Sonic the Hedgehog (2006)** (Sega / Sonic Team, 2006) · platformer
- What went wrong: long loading screens before and after almost everything, including short town dialogues and mission start screens; a camera that lost the character; physics that failed on slopes and rails. The time from "I want to try again" to playing again was measured in tens of seconds.
- Pillars: Minimum workload, Game flow, Emotion.
- Cost: considered the series' low point; Sega later delisted it †.
- Fixed: never, officially; a fan remake exists †.
- Lesson: loading between intent and action kills flow and makes retrying a decision instead of a reflex. Measure fail-to-play time; on the web, that includes fades, dialogs and asset loads.

### D. Motivation, trust and monetisation

**D1. Star Wars Battlefront II** (EA / DICE, 2017) · shooter
- What went wrong: hero characters (Darth Vader, Luke Skywalker) were locked behind roughly 40 hours of play each, or purchasable credits; gameplay-affecting "Star Cards" came from paid loot crates. EA's defence that the grind gave players "a sense of pride and accomplishment" became the most downvoted comment in Reddit's history.
- Pillars: Motivation (fairness), trust.
- Cost: EA pulled all microtransactions the night before launch; Belgian and Dutch regulators investigated loot boxes; the game sold below target †.
- Fixed: the March 2018 progression overhaul made progression linear and earned by play, and restricted purchases to cosmetics.
- Lesson: progress must be earnable by play at a rate that feels honest. Pay-to-progress is a trust loss first and a legal risk second; the fix that worked was "cosmetics only, everything else by play".

**D2. Diablo III, Real-Money Auction House and launch** (Blizzard, 2012) · action RPG
- What went wrong: the game required a constant online connection even solo, so launch day was "Error 37" for many; and the auction houses meant the most efficient way to get good gear was to buy it, so the core loop (kill monsters, find loot) became the *worst* way to progress. Blizzard said the auction house "undermined" the game.
- Pillars: Motivation (the optimal path bypasses play), Error prevention (the game literally failing to start).
- Cost: lasting reputational damage for a flagship franchise †.
- Fixed: Loot 2.0 (patch 2.0.1, February 2014) made drops smarter and more frequent; the auction houses closed on 18 March 2014; *Reaper of Souls* arrived a week later. Player sentiment reversed.
- Lesson: if the most efficient way to progress is anything other than playing, players stop playing. Audit every shortcut (purchase, trade, grind-skip) and ask whether it is better than the loop you built.

**D3. Dungeon Keeper (mobile)** (EA / Mythic, 2014) · strategy
- What went wrong: digging a single block of earth could take up to 24 hours unless the player spent premium gems; the in-game rating prompt sent 5-star ratings to the store but routed lower ratings to a feedback form. The UK's Advertising Standards Authority ruled (July 2014) that calling the game "free" was misleading.
- Pillars: Motivation, trust (dark patterns).
- Cost: widely cited as a textbook case of monetising frustration; the franchise has not returned †.
- Fixed: never; EA later said they "misjudged the economy" †.
- Lesson: a timer that stops play is friction designed to be sold; it converts a few players and loses the rest. Rating-prompt filtering is deception. If the game needs the player to wait, it needs a better loop.

**D4. Halo Infinite, launch progression** (343 Industries, 2021) · shooter
- What went wrong: multiplayer XP came only from the battle-pass challenges ("get 5 kills with a plasma pistol"), not from playing or winning. A dominant match could earn nothing; players felt the challenge list told them how to play, against their team's interest. Core features (co-op, Forge) also missed launch.
- Pillars: Motivation (progress ignores performance), Game flow.
- Cost: the free-to-play launch drew huge numbers that fell steeply within months †.
- Fixed: 343 added per-match XP within weeks (a "play a match" challenge stack, 23 November 2021), later performance-based match XP and career rank †.
- Lesson: progress should track effort and skill in the activity players came for. Challenges can add variety, but if they are the *only* progress, they replace the game with a checklist.

**D5. Concord** (Firewalk / Sony, 2024) · hero shooter
- What went wrong: in a genre where competitors are free, Concord launched at $40 with characters that were hard to tell apart in silhouette and role at a glance, no progression hook players could describe, and nothing in the first match that made it feel different from its rivals.
- Pillars: Motivation (no visible reason to return), Clarity (character readability).
- Cost: launched 23 August 2024, taken offline on 6 September 2024 with refunds; the studio was closed.
- Fixed: never.
- Lesson: the first session must show the difference. A player should be able to say in one sentence what this game offers that the alternatives don't; characters and roles should be identifiable by silhouette and colour before any text.

**D6. Artifact** (Valve, 2018) · digital card game
- What went wrong: players paid $20 for the game, then paid for every card pack, and could buy or sell cards on the Steam market, while the game offered no free progression, no unlocks and no ladder to climb. There was nothing to earn by playing.
- Pillars: Motivation (nothing earned by play), trust (pay twice).
- Cost: concurrent players fell by more than 95% within two months †; a reworked "Artifact 2.0" beta was abandoned in March 2021 and the game made free.
- Fixed: too late; the 2.0 beta added earned cards and progression, then was cancelled.
- Lesson: even in a game sold for money, playing must earn something visible. A design can be strategically excellent and still have no retention if there is no loop of effort → reward → new goal.

---

## 3. Redemptions: what the fix looked like

Documented fixes are the best evidence that a diagnosis was right. Use them as verified solutions, not as excuses to ship broken.

| Game | Launch failure | The fix | What it changed |
|---|---|---|---|
| Diablo III (2012) | Auction house beat playing; always-online | Loot 2.0 and auction-house closure (2014) | The loop became the best way to progress; sentiment reversed |
| Destiny (2014) | Story and rules outside the game | *The Taken King* (2015) put story in-game with characters | Became the template for the sequel |
| Star Wars Battlefront II (2017) | Pay-to-progress loot crates | Linear progression, cosmetics only (2018) | Trust partly rebuilt; the game grew for two more years |
| Skyward Sword (2011) | Repeated hints, mandatory motion | HD remaster (2021): optional Fi, no repeats, buttons | The complaints vanished from the HD reviews |
| Battlefield 2042 (2021) | No scoreboard, no classes | Scoreboard (2022), classes (2023) | Player ratings recovered to "mixed/positive" † |
| Halo Infinite (2021) | Challenge-only XP | Per-match and performance XP | Progression stopped dictating playstyle |
| No Man's Sky (2016) | Promised features missing; nothing to do | Years of free updates (Foundation, NEXT, Beyond…) | Trust rebuilt by delivering, not by apologising; now a model for recovery † |
| Final Fantasy XIV 1.0 (2010) | Cluttered, slow UI; poor performance | Rebuilt as *A Realm Reborn* (2013) with a new UI | One of the most-played MMOs; the studio told the story openly † |
| Overwatch 2 (2022) | New heroes locked behind a paid battle pass tier | Heroes unlocked for everyone (Season 10, 2024) | Removed the pay-to-access complaint † |

## 4. Sources

- Superman 64: Wikipedia; later interviews with Titus staff (e.g. Eric Caen) on licence constraints.
- Star Fox Zero: Wikipedia; contemporary reviews (Eurogamer, IGN).
- Steel Battalion: Heavy Armor: Wikipedia; contemporary reviews.
- Skyrim / SkyUI: Nexus Mods (SkyUI); Wikipedia.
- Fallout 4 dialogue: Wikipedia; Nexus Mods ("Full Dialogue Interface").
- Destiny / Grimoire: Wikipedia; Bungie's *The Taken King* coverage.
- Anthem: Jason Schreier, Kotaku, "How BioWare's Anthem Went Wrong" (2019); EA's February 2021 cancellation statement.
- Battlefield 2042: EA/DICE update notes (Update 3.3; Season 3 "Escalation"); Wikipedia.
- Cyberpunk 2077: CD Projekt Red patch notes; Wikipedia.
- Pokémon Go: Niantic's July 2016 update notice; Wikipedia.
- Skyward Sword HD: Nintendo's feature list for the HD release; Wikipedia.
- Final Fantasy XIII: Wikipedia; interviews with Motomu Toriyama.
- Fable III: Wikipedia; contemporary reviews.
- Dead Rising: Wikipedia; contemporary reviews.
- Sonic the Hedgehog (2006): Wikipedia.
- Star Wars Battlefront II: Wikipedia; EA's November 2017 and March 2018 statements; Reddit's most-downvoted comment.
- Diablo III: Blizzard's September 2013 auction-house announcement; patch 2.0.1 notes; Wikipedia.
- Dungeon Keeper mobile: UK Advertising Standards Authority ruling (July 2014); Wikipedia.
- Halo Infinite: 343 Industries community updates (November 2021); Wikipedia.
- Concord: Sony's September 2024 statement; Wikipedia.
- Artifact: Valve's March 2021 announcement; Wikipedia.
- Redemptions: Wikipedia entries for each; Naoki Yoshida's talks on *A Realm Reborn*; Hello Games update history.
