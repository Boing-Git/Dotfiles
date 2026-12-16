# M3E system tokens

Values from androidx.compose.material3 (as pinned by `quickshell/Design language/src/tokens/defaults/`). When the package and this page disagree, the package wins.

## Colour roles

| Role | Use it for |
|---|---|
| surface | the window / panel background (the 60%) |
| surface_container_lowest … highest | steps of containment: cards, tiles, fields, the inactive switch track (highest) |
| on_surface / on_surface_variant | main text and icons / secondary text, hints, inactive icons |
| primary / on_primary | the one active thing: the selected item, the main action, a slider's active track, the handle, the stop dot (the 10%) |
| primary_container / on_primary_container | a highlighted but not main thing: a focused field, a FAB, a vibrant toolbar |
| secondary_container / on_secondary_container | the selected item in a list or nav, tonal buttons, a slider's or progress's **inactive** track (the 30%) |
| tertiary / tertiary_container | contrast accents: a third state (e.g. "nearly full"), complementary highlights |
| error / error_container | errors and destructive actions only |
| outline / outline_variant | outline buttons and inputs / hairlines and dividers (decorative) |
| inverse_surface / inverse_on_surface / inverse_primary | snackbars and tooltips |
| scrim | dimming behind a dialog or over art (32% typical) |
| *_fixed, *_fixed_dim | colours that stay the same in light and dark |

A colour is always a role pair: content on its container (`on_X` on `X`). Never put a role colour on another container than its pair.

## State layers (opacity of the content colour over the container)

hover 0.08 · focus 0.10 · pressed 0.10 · dragged 0.16 · disabled content 0.38 · disabled container 0.12

## Shape scale (corner radius)

none 0 · extraSmall 4 · small 8 · medium 12 · large 16 · largeIncreased 20 · extraLarge 28 · extraLargeIncreased 32 · extraExtraLarge 48 · full (height / 2)

The 35 expressive shapes, by their keys in `m3shapes.js` (`paths`, 100 × 100 SVG, in shared/ and puffy/core/primitives/): Circle, Square, Slanted, Arch, Flag, Arrow, Semicircle, Oval, Pill, Triangle, Diamond, Clamshell, Pentagon, Gem, VerySunny, Sunny, 4SidedCookie, 6SidedCookie, 7SidedCookie, 9SidedCookie, 12SidedCookie, GhostIsh, 4LeafClover, 8LeafClover, Burst, SoftBurst, Boom, SoftBoom, Flower, Puffy, PuffyDiamond, PixelCircle, PixelTriangle, Bun, Heart. Scale the path to the item's size; never hand-draw a polygon.

## Typography (size / line height, px; weight regular unless noted; emphasized = one step heavier)

| Style | Size / line | Weight | Emphasized |
|---|---|---|---|
| displayLarge | 57 / 64 | 400 | 500 |
| displayMedium | 45 / 52 | 400 | 500 |
| displaySmall | 36 / 44 | 400 | 500 |
| headlineLarge | 32 / 40 | 400 | 500 |
| headlineMedium | 28 / 36 | 400 | 500 |
| headlineSmall | 24 / 32 | 400 | 500 |
| titleLarge | 22 / 28 | 400 | 500 |
| titleMedium | 16 / 24 | 500 | 700 |
| titleSmall | 14 / 20 | 500 | 700 |
| bodyLarge | 16 / 24 | 400 | 500 |
| bodyMedium | 14 / 20 | 400 | 500 |
| bodySmall | 12 / 16 | 400 | 500 |
| labelLarge | 14 / 20 | 500 | 700 |
| labelMedium | 12 / 16 | 500 | 700 |
| labelSmall | 11 / 16 | 500 | 700 |

Google Sans Flex / Roboto Flex are the reference faces; the project's own font family is fine, the scale is what matters.

## Motion

Springs (damping ratio, stiffness):

| Scheme | Speed | Spatial | Effects |
|---|---|---|---|
| expressive | fast | 0.6, 800 | 1, 3800 |
| expressive | default | 0.8, 380 | 1, 1600 |
| expressive | slow | 0.8, 200 | 1, 800 |
| standard | fast | 0.9, 1400 | 1, 3800 |
| standard | default | 0.9, 700 | 1, 1600 |
| standard | slow | 0.9, 300 | 1, 800 |

- Spatial = position, size, shape, rotation (may overshoot). Effects = colour, opacity (never overshoots).
- Expressive for quick, delightful surfaces (OSDs, media, launchers, FABs); standard for dense or serious ones (settings lists, data).
- Size picks speed: small things (a button, a switch) fast; a panel or sheet default; full-screen slow.
- On screen and moving: the critically damped feel (damping 1, 380–700); entering or exiting: fast spatial (ux-expert law 8).

Bezier fallbacks (when springs aren't available), with M3 durations (ms: short 50–200, medium 250–400, long 450–600):

| Name | cubic-bezier | For |
|---|---|---|
| emphasized | (0.2, 0, 0, 1) (two-segment path on Android) | most on-screen moves |
| emphasized decelerate | (0.05, 0.7, 0.1, 1) | entering |
| emphasized accelerate | (0.3, 0, 0.8, 0.15) | exiting |
| standard | (0.2, 0, 0, 1) | small utility moves |
| standard decelerate | (0, 0, 0, 1) | small entering |
| standard accelerate | (0.3, 0, 1, 1) | small exiting |

## Density and targets

Minimum interactive target 48 × 48 (desktop may go to 40 with pointer input; keep the visual size, grow the hit area).
