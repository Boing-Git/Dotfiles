# Puffy: launcher, squircle, Liquid Glass (handoff)

Work in progress on `puffy/liquid-glass`, branched from `dev`. Not merged, and not on the live desktop.

## Asked for
1. Every way of moving round the wallpaper switcher also works in Puffy's new app launcher.
2. `/` and every tool in it use the new launcher's cards.
3. The centred icon behind the enlarged app card goes.
4. The squircle setting (`cornerPower`) changes the outer rounding of every component.
5. Puffy has the Liquid Glass design language in detail, with full settings, and an option that turns
   the inner components black and white, like Dial-E's.

## Written
- 1–3: `puffy/core/primitives/HeroCarousel.qml`, `puffy/windows/Launcher.qml`, `puffy/windows/Launcher/`. Tested.
- 4: `Squircle.qml`, `SquircleMask.qml`, `SquircleCut.qml` over `shared/shaders/squircle.glsl`.
- 5, glass: `GlassScene.qml` (what is behind a window), `GlassBody.qml` (a panel's glass), `shared/shaders/puffyglass.*`,
  `puffy/daemons/Wallpapers.qml` (the picture on each screen, from awww's cache). On when `Vars.glass` is.
- 5, settings: 15 finer `glass*` settings in `shared/Shared.qml`, on the Settings app's All shells page; Dial-E's `Prefs.liquid*`
  now read them. On / off is Settings → Puffy → Quick & presets → Global style.
- 5, black and white: `componentColors` ("scheme" | "mono"); `Theme.part()`, `picked()`, `onPicked()` in `puffy/theme/Theme.qml`.
- Bugs fixed on the way: `_liquidGlass` was indented in `variables.js`, so the settings tool couldn't find it; hidden level
  OSDs took the wheel over the launcher; symbols were cut or off centre (`shared/SymbolIcon.qml`).

## Seen working (photos in a hidden test desktop without Hyprland)
Glass on the pill, launcher, wallpapers, control center, colour schemes, power menu, clipboard, emoji, /ask, cheat sheet,
overview and game library, over one wallpaper with the dark theme. Black and white on six of those.

## Not checked
- The last edits: quieter words at 0.8 ink, the glass's light limit from `on_surface_variant`, washes for the Wi-Fi /
  Bluetooth squares and the media tracks, the media card without cover art, the glass waiting for its scene.
- This branch itself hasn't been run: the photos came from a copy that also had uncommitted local edits.
- Glass over windows (Snapshot, Live): needs Hyprland. Light theme, bright wallpapers, Left / Right / Top, Floating.
- Glass on the desktop widgets, notifications, media island, polkit, level OSD, workspaces; Reduce transparency, Game mode.
- Dial-E after its settings moved, and Droplet after `Soften.qml` and `tinted.glsl` were split out of its glass.
- The Settings app's new rows.

## Left to do
Nothing written is missing; what's under "Not checked" needs the real desktop.

Done since the first handoff:
- `scripts/tests/droplet-glass.test.py` knows `Soften.qml`, `tinted.glsl`, Puffy's glass and squircle shaders and all the shared
  `glass*` settings, and fails when a `.qsb` is older than the values its shader reads.
- `quickshell/scripts/build-shaders.sh` builds `shared/shaders/*.vert` too. Every `.qsb`, rebuilt, came out the same.
- The READMEs and Guide's features (a new one, `puffy-glass.json`).
- Guide lost the group of the finer glass settings (it reads only plain strings out of `CommonSettings.qml`): fixed.

## Tests on this branch
All of `scripts/tests/*.test.py` and `*.test.js` pass. A fresh clone, with no desktop set up from it, stops three of them, which
need files git doesn't have: `settings-schema.test.js` and `publish.test.py` (`~/.config/color-schemes/current/`), `guide.test.py` (`skills/`).

## Good to know
- Uncommitted local edits already make Droplet and Dial-E share Glass colour / blur / bend. Here `droplet/Settings.qml`
  still has its own three, and `droplet-glass.test.py` checks them: that part goes with them. Expect small conflicts in Prefs,
  variables.js, Shared, CommonSettings and shell.qml.
- After changing a shader, build its `.qsb` (`qsb --glsl "100 es,300 es,120,150,330" -o X.qsb X`) and commit both.
- `puffy/` is what the live desktop runs from: files checked out there reload it at once.
- `quickshell/CLAUDE.md`: UI there is only edited when asked; functionality may be.
