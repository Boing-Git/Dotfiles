# Apple: Human Interface Guidelines and Liquid Glass

Liquid Glass (June 2025, iOS/macOS 26) is Apple's first design language unified across every platform. The HIG now rests on three principles: **Hierarchy, Harmony, Consistency**. Reception was mixed and Apple later dialled the transparency back, which is itself a lesson: legibility beats effect.

## What makes it feel premium

1. **Content leads, controls float.** Glass is a *navigation layer* above content, never in it and never stacked on other glass. Controls lift as you scroll (scroll-edge effects replace hard dividers with a soft blur). Why it works: the user's material (photos, text, the wallpaper) is the hero; chrome is light and recedes.

2. **Concentric geometry (Harmony).** Corner radii nest: an inner element's radius = outer radius − the inset between them, so everything looks drawn with one compass, and the software's curves match the hardware's. This single rule removes most "something's slightly off" feelings.

3. **Inevitability of motion.** Apple motion rarely bounces hard; it is critically or slightly under-damped, starts the instant the finger moves, follows the finger 1:1 while held, and decelerates with a familiar curve on release. Rubber-banding at limits tells you where the edge is without a wall. Transitions are *spatial*: the thing you tapped becomes the thing that opens (zoom/morph transitions), so you never lose the thread.

4. **Consistency as predictability.** Same gesture, same result, everywhere; same control looks the same in every app; system components over custom ones. Consistency "stretches across contexts without forcing uniformity": a sidebar on Mac and a tab bar on phone are the same hierarchy in different clothing.

5. **Feedback is tiered.** Haptics are tiny and semantic (selection tick, success, warning), sounds are rare and quiet, visual feedback is instant (highlight on touch-down, not touch-up). Nothing fires twice for one event.

6. **Finish.** Optical alignment over mathematical, hairlines at 0.5 pt / 1 px exact, SF Symbols weights matched to text weight, type that scales with Dynamic Type, no text truncation surprises, dark and light both first-class.

## Rules of thumb worth stealing

- Decide the content layer and the control layer; never decorate the content layer.
- Nest radii concentrically (inner = outer − inset). Capsules for large controls.
- Follow the pointer 1:1 while pressed; release into a short, inevitable settle; rubber-band at limits.
- The element you act on carries the transition (grow from where you clicked, shrink back to it).
- Pressed state on touch-down; feedback within one frame.
- One haptic/sound per event, sized to it.
- When an effect hurts legibility, the effect loses.

## Pitfalls specific to Apple-flavoured UI

- Glass/blur on everything: heavy, illegible, and it flattens hierarchy instead of building it.
- Blur over moving content on a weak GPU: dropped frames read as cheap faster than any flat design.
- Bouncy M3-style overshoot inside an otherwise Apple-calm UI: the two vocabularies clash.
- Custom controls that almost look like system ones: the uncanny valley of consistency.

## Applying to a desktop shell

- Treat the wallpaper and windows as content; shell surfaces are the control layer: translucent or a surface step up, never busy.
- Open a dial *from* the corner you hovered, close it back *into* it (spatial continuity).
- Concentric rings: each ring's radius should relate to the dial's radius by a fixed inset, and badges/caps inside should use nested radii.
- Keep a single settle curve for everything that follows the hand (drags on rings, knobs, sliders).

Sources: developer.apple.com/design/human-interface-guidelines (Hierarchy, Harmony, Consistency), WWDC25 "Meet Liquid Glass" (219) and "Get to know the new design system" (356), developer.apple.com/documentation/technologyoverviews/liquid-glass.
