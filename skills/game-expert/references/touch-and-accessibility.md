# Touch / mobile controls and accessibility

## Touch targets

- Minimum: 44×44 pt (Apple) / 48×48 dp (Android) with ≥8 px spacing. NN/g: ~1×1 cm, 2 mm spacing.
- Primary in-game actions: 64–80 dp. If a mis-tap costs a run, go bigger.
- **Hit area ≠ artwork.** The invisible touch region can (and usually should) be larger than the visible icon.
- Press feedback must be visible *outside the thumb*: glow, ring, scale, or an offset indicator, since the finger covers the button itself.

## Thumb zones (phone held in landscape or portrait)

- **Natural zone**: bottom third, holding side → movement and primary action.
- **Stretch zone**: middle band, far corners → secondary actions.
- **Hard zone**: top of the screen → status display only, nothing the player must hit under pressure (pause is OK up there because it's deliberate).
- Keep the area directly under the resting thumb free of unrelated buttons (accidental presses).
- Support left-handed mirroring for any "left moves, right acts" layout.

## Virtual joysticks and gestures

- **Fixed** joystick: always in the same place; best for constant use (twin-stick).
- **Dynamic/floating**: appears where the thumb lands, within a defined region (often the left half). Usually the best default: ergonomic and less clutter.
- Tune: dead zone (~10–15% of radius), clamp radius, optionally let the base follow the thumb if it drags far beyond the radius.
- Show the stick only while touching, or keep it faint, so it doesn't cover the playfield.
- Swipe controls: tune distance/velocity thresholds, and make them adjustable. Swipes should queue a direction if made slightly early (input buffering).
- Avoid required simultaneous two-thumb gestures for core actions; offer a one-handed option where feasible.
- Don't let the browser steal gestures in web games: `touch-action: none` on the game surface, prevent pull-to-refresh / double-tap zoom, handle `pointercancel`.
- Haptics: short ticks on meaningful events only; constant buzz drives uninstalls. Provide a toggle.

## Multi-input (web/desktop games)

- Support keyboard (arrows + WASD), mouse/touch, and gamepad where practical; switch on-screen prompts to the last-used input.
- Every menu must be reachable with the gameplay input (no mouse-only menus in a keyboard game).
- Input buffering and coyote-time-style forgiveness make controls feel fair: accept an input a few frames early and execute it when possible.

## Accessibility (Game Accessibility Guidelines, gameaccessibilityguidelines.com)

**Basic, do these always:**
- Readable default font size; simple text formatting; high contrast text/UI vs. background.
- **Never convey essential info by colour alone** (add shape, icon, pattern or label) or **sound alone** (add a visual cue).
- Separate volume controls (music / SFX / voice) and mute.
- Large, well-spaced touch controls; controls that are simple or have a simpler option; remapping where feasible.
- Interactive tutorials; simple, clear language; players can progress text at their own pace.
- Avoid flickering and repetitive high-contrast patterns (photosensitivity).
- A range of difficulty levels; get into a game without many menu layers; save all settings.

**Intermediate, strongly recommended:**
- Make interactive elements clearly identifiable.
- Distinct sounds for key objects and events.
- Option to reduce/disable background motion, screen shake and flashes (honour `prefers-reduced-motion` on web).
- Reminders of controls and current objective available during play.
- Alternatives to holding buttons down; avoid button-mashing; avoid requiring precise timing where it isn't the point.
- Practice mode without failure; adjustable game speed; assist modes; difficulty adjustable mid-game.
- Resizable UI; choice of cursor/highlight colour.
- Autosave.

**Colour-blind check:** the common confusions are red/green (deuteranopia/protanopia) and blue/yellow (tritanopia). Test palettes in a simulator, and pair colour with a second channel (shape, icon, brightness).

**Contrast:** aim for WCAG AA (4.5:1 for small text, 3:1 for large text and essential UI graphics) for anything the player must read.
