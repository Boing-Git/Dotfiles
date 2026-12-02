# Settings

The dotfiles' settings app: Hyprland, the theme, the three shells and the apps, each with its
settings and (for Hyprland and the shells) its motion, in one Material 3 Expressive window. Every
shell opens it: Dial-E's Settings → Motion, Puffy's Settings → Motion Editor, Droplet's Tools →
Motion, or `scripts/settings [place[/tab]]` (`scripts/motion [hyprland | dial-e | puffy | droplet]`
opens a Motion tab). It is its own Quickshell instance (`qs -p shared/settings`), so it can't take
a shell down.

## Places

A navigation rail (expanded on a wide window, 96 px otherwise; the menu button switches), each
place with its tabs. The window goes down to 640 × 480, the pages folding as M3's adaptive layouts
do: narrower, Hyprland's curve panel moves under the graph and the lists narrow; compact, the
lists fold into a menu on the picked thing's name.

| Place | Tabs | Where its settings live |
|---|---|---|
| Hyprland | Settings · Animations | `omniformis hypr list/set` (`hypr/modules/variables.lua`) · Motion's Hyprland page |
| Theme | Scheme | `~/.config/color-schemes`, set with `omniformis theme set <name> <mode>` |
| Dial-E | Settings · Motion | Dial-E's Prefs over IPC (`prefs listJson / set`; it must run) · `quickshell/motion.js` |
| Puffy | Settings · Motion | `omniformis qs list/set` (`puffy/theme/variables.js`) · `puffy/theme/motion.js` |
| Droplet | Settings · Motion | `~/.local/state/droplet/settings.json`, `scripts/screentime.py`, `screenpilot backend` · `droplet/motion.js` |
| Terminal, Visualizer, Monitor, Fetch, Prompt | Settings | `wezterm/wezterm.lua`, `cava/config`, `btop/btop.conf`, `fastfetch/config.jsonc`, `starship.toml` |

A settings page is `SettingsList`: M3 list items in their groups, one control each (a switch, up
to four choices as a connected button group, more in a menu, a slider for a ranged number, a text field
for the rest), a "back to the default" button where the source knows the default, and the search
bar in the top app bar narrowing it. `schema.js` turns every source into that one shape; the
apps' files are read and written there in place (only the changed value's characters), tested
by `scripts/tests/settings-schema.test.js`.

## Motion

- **Hyprland's animations**: everything in [the animations page of the docs](https://wiki.hypr.land/configuring/core/animations/)
  for Hyprland 0.57's Lua config: all 34 leaves, per leaf on / off, curve, speed, style and the
  options that belong to it; curves (beziers by their handles, springs by mass, stiffness and
  damping); start from any style in `hypr/modules/animations/`. Previews run Hyprland's own maths;
  *Try it on the desktop* plays it for real and puts everything back itself. Every change is
  applied live (`hyprctl eval`) and saved as `hypr/modules/animations/Custom.lua`; Ctrl+Z undoes.
- **The vertical variant** (Puffy's pill on a side) is no second file: `hypr/modules/animations.lua`
  loads the style and turns its workspace slides vertical (`slide` → `slidevert`, `slidefade N%`
  → `slidefadevert N%`), and the live apply does the same (`curves.js` `verticalStyle`).
- **The shells' motion**: every shell keeps its motion in one `motion.js` of one format, the
  comment above a value its help, `// ── name ──` a group:

  ```js
  const springs = { travel: { stiffness: 300, dampingRatio: 0.58 }, };   // Dial-E, Droplet
  const curves = { standard: { bezier: [0.2, 0, 0, 1] }, };               // Puffy
  const durations = { base: { duration: 240 }, };                         // Puffy
  ```

  The Motion tab lists them by group, shapes one (sliders, or a bezier's handles), plays it in
  that shell's own example (Dial-E: a corner dial opening, turning, switching a tile, shaking;
  Puffy: the clock pill growing into a panel; Droplet: a drop budding out of the seed and drawn
  back in, the password row, the assistant's drop), and *Apply* rewrites only the numbers in that
  one file; the shell reloads to use them.

## Look

Material 3 Expressive to the token (`quickshell/Design language/src/tokens/defaults`): `Look`
(the type scale, the shape scale, state layers, M3E's standard springs as QML curves), `Txt`
(text in a type role), `Icon` (a Material Symbol as one vector shape, Dial-E's SymbolIcon way, so
filled icons fill solid), `Button`, `IconButton`, `Chip`, `ButtonGroup` (M3E's connected button
group), `Toggle` (switch), `Slide` (M3E's slider, discrete with ticks for a few steps, continuous
otherwise, and its field), `TextField`, `SearchBar`, `ChoiceMenu` (M3E's vertical menu), `Tabs`,
`NavRail`, `Snackbar`.
Colours are always the theme's roles (`Colors.qml` links the current scheme).

## Files

- `shell.qml`: the window, the places, the sources, the test window and layer (*Try it*), IPC
  (`qs ipc -p shared/settings call settings open <place[/tab]>` / `leaf <name>` / `close`).
- `Hypr.qml`, `Shells.qml`: Motion's two stores. `curves.js`: Motion's maths, the tree, the Lua,
  the `motion.js` format (tested by `scripts/tests/motion-curves.test.js`).
- `CommandSettings.qml`, `FileSettings.qml`, `DropletSettings.qml`: the settings sources;
  `schema.js`: what each page shows.
- `MOTION_DRY=1` sends and writes nothing; `MOTION_HYPR_DIR` / `MOTION_SHELLS_DIR` point Motion at
  copies (for tests).
