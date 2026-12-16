# Original ideas: being unique inside the UI's own language

Read this when the user asks for ideas, "what should I add next", how to stand out, or says the UI feels generic or like everyone else's.

## Where uniqueness comes from

The ideas people remember were not new decorations. Each one is a product's own rules followed further than anyone had followed them:

- **Apple's Dynamic Island**: a constraint (the camera cutout) given verbs the system already had (morph, expand, hand over). Nothing new was drawn; the cutout became a noun.
- **Google's shape morph**: the shape library plus the spring, applied to state. Loading, selection and identity all became "a shape turning into another shape".
- **Nothing's Glyph**: the reduction rule ("only what informs, in light and dots") applied to a surface nobody was using.

So the method is not "brainstorm features". It is: **write down the UI's grammar, find where the grammar is not yet applied, and apply it there.** An idea made this way feels inevitable, because the user already knows its nouns and verbs. An idea imported from another product feels like a costume, however good it was at home.

## Step 1: Write the grammar from the code

Do this before proposing anything, and from the real files, not from memory. Three lists and one sentence:

- **Nouns**: the things the UI is made of. Look at the primitive/component folder and the names in the settings files.
- **Verbs**: what the user (or the UI) can do to a noun. Look at signals on the base components, gesture handlers, hint texts and onboarding copy.
- **Laws**: what is always true. Where things come from, what position means, what size, shape and colour each mean, what never appears (for example: "no rectangles", "no lists").
- **The signature sentence**: how the product describes itself in its own words (onboarding, README). Every idea should make that sentence more true.

Show the user this grammar in a few lines. If they correct it, the correction is worth more than any idea.

## Step 2: Find the open seams

Seams are places the grammar reaches but nothing lives yet. Check each kind:

| Seam | How to find it | Question to ask |
|---|---|---|
| **Verb × noun gaps** | Make the grid of verbs against nouns; mark which pairs exist | This verb works on A. What would it mean on B? |
| **Unused inputs** | List what the gesture code already measures but throws away: speed, direction, distance from centre, dwell, pressure, which button | What could a fast version mean that a slow one doesn't? |
| **Unused states** | Closed, idle, empty, loading, error, first run, "nothing playing" | What does this state say right now? Could it say one useful thing? |
| **Unused places** | Empty slots, the gap between two parts, the back or edge of a part | What has earned this place? |
| **Two at once** | Things that are only ever used alone | What happens when these two meet? |
| **The generic leftovers** | Features the user still gets from somewhere else, or that are built the way every product builds them (a list, a toast, a panel) | How would this grammar say that, with no new noun? |

## Step 3: Operators

Six moves that turn a seam into an idea. Name the one used; it shows the idea is derived, not random.

1. **Verb transfer**: give an existing verb to a noun that lacks it.
2. **Noun collision**: let two nouns meet and decide what the meeting means (drop A on B).
3. **Law stretch**: use a dimension a law already has but only uses once (if radius means depth for two levels, what is a third?).
4. **Translate the generic**: restate a standard feature using only existing nouns and verbs.
5. **Read the hand**: use an input the gesture already produces (speed, reach, direction) as intent.
6. **Invert the quiet state**: make the closed or idle state carry one piece of information.

## Step 4: Filters

An idea has to pass all five. Say which ones a rejected idea failed; that is as useful as the ideas that passed.

- **Only-here test**: could this ship unchanged in a bar, a panel or a phone UI? If yes it is a feature, not a signature. Keep it only if it is needed, and don't call it unique.
- **Sentence test**: can it be described with the grammar's existing nouns and verbs, and no new noun? A new noun is a new thing to learn and to maintain. One new noun per release is a lot.
- **Pillar test**: which of the five pillars does it serve? "It would look cool" is none of them.
- **Reuse test**: which existing parts build it? An idea that needs three new primitives is a project; an idea that needs a new property on one is a weekend.
- **Day-300 test**: is it still good on the 500th use, or only on the first? Delight that costs time on every use turns into a tax. See `staying-one-with-the-user.md`.

## Step 5: Write it up

```
### <name in the UI's own words>
**In one sentence**: <existing verb> a <existing noun> ... to ...
**Seam and operator**: which gap it fills, which move made it
**Why only here**: what about this grammar makes it possible
**Built from**: existing parts and signals (file:line), plus what is new
**First use / 500th use**: how it is discovered, and why it doesn't wear out
**Risk**: what it could break (a law, a habit, a frame budget) and the guard
```

Give three to six, ranked by (felt character × how much it reuses). Mark one as the one to build first and say why.

## Traps

- **Novelty gestures with no visible path.** A clever gesture nobody finds is not unique, it is absent. Every idea needs its discovery (see "Teaching gestures" in `premium-signals.md`).
- **A new noun per idea.** The grammar gets wider, not deeper, and the product starts to feel like a collection.
- **Borrowed signatures.** An island, a glyph light, a glass sheet. These are someone else's grammar; borrow the mechanism (constraint into noun, reduction into signal) and never the form.
- **Uniqueness by decoration.** Mascots, particles, themes. They pass none of the filters.
- **Too many ideas.** Thirty ideas is a brainstorm; four that pass the filters is a direction.
- **Repeating old ideas.** Check what the UI already does before proposing; and when asked again later, derive fresh ideas from the current grammar instead of repeating a remembered list.
