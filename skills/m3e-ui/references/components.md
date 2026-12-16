# M3E components: the numbers

px = dp at scale 1. Where the project's design-language package has the component (`quickshell/Design language/src/tokens/defaults/<file>.ts`), its file is named and wins over this page.

## Buttons (button.ts)

| Size | Height | Padding inline | Icon | Round corner | Square corner | Pressed corner |
|---|---|---|---|---|---|---|
| XS | 32 | 12 | 20 | 16 | 12 | 8 |
| S (default) | 40 | 16 | 20 | 20 | 12 | 8 |
| M | 56 | 24 | 24 | 28 | 16 | 12 |
| L | 96 | 48 | 32 | 48 | 28 | 16 |
| XL | 136 | 64 | 40 | 68 | 28 | 16 |

Variants: filled (primary / on_primary), tonal (secondary_container), outlined (outline_variant 1 px, from M size up thicker), text, elevated (surface_container_low). Toggle buttons: unselected round ↔ selected square (or the reverse) — the shape says "on". Press: the corner springs down to "pressed" (spatial fast), back on release. Minimum width 58.

## Icon buttons (icon-button.ts)

Heights XS 32 · S 40 · M 56 · L 96 · XL 136; widths narrow / uniform / wide (S: 32 / 40 / 52; M: 48 / 56 / 72). Icon XS 20, S 24, M 24, L 32, XL 40. Round corner = height / 2; selected round → medium corner. Standard (no container), filled, tonal, outlined.

## Button groups (button-group.ts, segmented-button-group.ts)

- Standard group: 12 px between buttons. Pressing one grows it (×1.08 here; Android: +15% width) and squeezes its neighbours (×0.94), on the expressive fast spatial spring.
- Connected group (single / multi select, replaces segmented buttons): 2 px gaps, the group's outer corners full, inner corners small (8 at S); the selected one's corners go full (it becomes a pill inside the group) and fills secondary_container (or primary for the vibrant version).

## Split button (split-button.ts)

A leading button and a trailing menu chevron button, 2 px apart; inner corners 4 (S), outer full; the trailing button turns fully round while its menu is open and the chevron rotates 180°. Heights as buttons (XS 32 … XL 136).

## FAB and FAB menu (floating-action-button.ts, fab-menu.ts)

FAB 56 (corner 16), medium 80 (corner 20), large 96 (corner 28); container primary_container (or tonal / surface). Extended FAB: 56 / 80 / 96 tall with label. FAB menu: the FAB morphs into a close button (56 round), menu items are 56 tall pills in primary_container stacked above it with 4 px gaps, staggered on the expressive spring.

## Toolbars (floating-toolbar.ts)

Floating toolbar: 64 tall, full corner, 8 px content padding, 4 px between items, 16 px from the screen edge; standard = surface_container / on_surface, vibrant = primary_container / on_primary_container. Docked toolbar: 64 tall, full width, surface_container. A floating toolbar may hide on scroll down and come back on scroll up ("quick return"); a search or app bar that the user must always reach stays pinned instead.

## Slider (not in the package; androidx M3E slider)

| Size | Track | Handle height | Track corner | Inset icon |
|---|---|---|---|---|
| XS | 16 | 44 | 8 | — |
| S | 24 | 44 | 8 | — |
| M | 40 | 52 | 12 | 24 |
| L | 56 | 68 | 16 | 24 |
| XL | 96 | 108 | 28 | 32 |

- Handle: a bar 4 wide (2 while dragged), handle height as above, full corners, primary.
- Gap: 6 px of nothing either side of the handle; the track's corners beside the handle are 2.
- Active track primary, inactive secondary_container; stop indicator 4 px dot in primary inside the inactive end (inset ≈ track/4, max 6); it hides when the handle reaches it.
- Discrete slider: tick dots (4 px) along the track, on_primary on the active part, on_secondary_container on the inactive.
- Value label while dragging: a bubble above the handle, inverse_surface with labelLarge inverse_on_surface.
- Centered slider: active part from the middle. Range slider: two handles.
- Vertical: same numbers, turned.

**The thin slider / media seekbar** (Android 16 media controls): the wavy-progress geometry made seekable: a 4 px stroke (the same thickness straight and wavy), wavy (amplitude 3, wavelength 40) while playing, flat when paused, the bar handle (4 wide, ≈ stroke + 12…14 tall) with 4 px gaps, inactive part secondary_container with the 4 px stop dot. Curved round album art is still this slider.

## Progress (linear-progress.ts, circular-progress.ts, wavy-progress.ts)

- Linear: 4 px track and indicator, full corners, 4 px gap between them, 4 px stop dot at the end (primary), track secondary_container. Indeterminate cycle 1750 ms.
- Wavy linear: container 10 tall, stroke 4, wavelength 40 (determinate) / 20 (indeterminate), wave travels one wavelength per 1000 ms, amplitude grows in 500 ms (0.2, 0, 0, 1) and shrinks with (0.3, 0, 0.8, 0.15).
- Circular: 48 diameter, 4 stroke, 4 gap; wavy circular amplitude 1.6, wavelength 15; indeterminate cycle 6000 ms.

## Loading indicator (loading-indicator.ts)

48 × 48 container, the morphing shape ≈ 38 inside, primary (contained: on_primary_container on a primary_container circle). It morphs through SoftBurst → 9SidedCookie → Pentagon → Pill → Sunny → 4SidedCookie → Oval while rotating (global rotation 4666 ms, cycle 4550 ms, morph spring 0.6 / 200). For waits under ~5 s with no known progress; known progress gets a progress indicator.

## Switch (switch.ts)

Track 52 × 32, full corner, 2 px outline when off. Handle 16 off, 24 on, 28 pressed; optional 16 px icon in it. On: track primary, handle on_primary, icon on_primary_container. Off: track surface_container_highest, outline + handle outline. State layer 40 round the handle.

## Search bar and search view (no package file; androidx SearchBar)

- Bar: 56 tall, full corner, surface_container_high, leading search icon 24 at 16 px in, hint in bodyLarge on_surface_variant, typed text on_surface, trailing icons / avatar 30.
- Search app bar (M3E): the search bar sits in the top app bar; the app bar is surface, and turns surface_container when content scrolls under it.
- Placement: pinned (sticky) above what it searches; the list scrolls under it (see `quickshell/Design language/site/app/globals.css` `.bar`: position sticky, surface_container at 88%, a 1 px outline_variant hairline under it).
- Docked search view (desktop): results drop from the bar in a surface_container_high container with extraLarge corners; full-screen search view on narrow windows.

## Lists

- List item one line 56, two lines 72, three lines 88; leading icon 24 or avatar / image 40–56; 16 px side padding.
- M3E grouped (segmented) list: items in a group with 2 px gaps; the group's first and last items carry large (16) outer corners, the inner corners are extraSmall (4); container surface_container (or _low on a container); selected item secondary_container with its leading icon going from circle to rounded square in primary.

## Carousel

Variants hero (one big item, small ones beside), multi-browse (large, medium, small), uncontained, full-screen. Items extraLarge corners (28), 8 px apart; small items at least 40 wide (masked, content parallaxes as items grow); the large item snaps.

## Menus (menu.ts)

Container surface_container (standard) or tertiary_container (vibrant), corner large (16) in M3E, items 44–48 tall, labelLarge; the selected item gets its own rounded container (secondary / tertiary) inside the menu, 2–4 px from the menu's edge; groups separated by gaps, not dividers.

## Dialogs (dialog.ts)

surface_container_high, corner extraLarge (28), 24 px padding, headlineSmall title, bodyMedium supporting text on_surface_variant, text buttons right-aligned; scrim behind.

## Chips

32 tall, corner small (8), labelLarge, 1 px outline_variant when unselected; filter chip selected: secondary_container with a check icon; input chip with trailing close.

## Navigation (navigation-bar.ts, navigation-rail.ts, navigation-drawer.ts)

- Bar: 64 tall in M3E (flexible), items icon 24 + labelMedium; active indicator a 56 × 32 pill (secondary_container) behind the icon; horizontal items (icon beside label) in medium widths.
- Rail: collapsed 96 wide, expanded 220–360; same indicator; the FAB sits at its top.
- Drawer: items 56 tall, full-corner active indicator secondary_container.

## Tooltip and snackbar (tooltip.ts, snackbar.ts)

Plain tooltip: inverse_surface, corner extraSmall (4), bodySmall, 24 tall. Rich tooltip: surface_container, corner medium (12). Snackbar: inverse_surface / inverse_on_surface, corner extraSmall (4), 48 tall (one line), action in inverse_primary.
