# shared

What more than one shell uses, one copy of each, and the apps that run beside any shell.

A shell can't import above its own folder, so each links what it needs next to the QML that uses
it. Edit the files here; every shell picks the change up.

## Linked into the shells

| File | What it is | Linked in |
|---|---|---|
| `Shared.qml` | the settings every shell shares (Settings app → All shells): Do not disturb, the font, the music's stretch, the liquid glass (`glass*`), Reduce motion, the action sounds, the AI and its glow, automations, the mascot, OmniAction's menu, the lock screen's time and date. Kept in `~/.local/state/dotfiles-shared.json` | every shell, Settings |
| `Brightness.qml` | the screen's one brightness, every shell's sliders and keys; the last level set is kept in `~/.local/state/dotfiles-brightness` | Droplet, Puffy (Dial-E keeps the same file) |
| `Mascot.qml` | the mascots (Dial-E, Puffy, Droplet) | every shell, Settings |
| `SmoothText.qml`, `SmoothInput.qml`, `SymbolIcon.qml` | words, fields to type in and icons (Material Symbols Rounded), smooth at any size: always these, never a plain `Text` or a second icon (`scripts/tests/smooth-text.test.js`) | every shell and app |
| `m3shapes.js` | the 35 M3 Expressive shapes and their measuring | every shell, Settings |
| `SpringValue.qml` | a number that moves like a spring | Droplet, Spotlight, Puffy's mascot, Settings (Dial-E has its own, which follows its Bounce setting) |
| `CanvasOverview.qml` | the Infinite layout's zoom out (`qs ipc call canvas toggle`) | every shell |
| `Cover.qml` | a song's cover: asked for again when it won't load, and kept until the next one is ready | Dial-E, Droplet, Spotlight, Puffy, the desktop widgets |
| `Cava.qml`, `music.js` | what's playing, as cava hears it, and a shape stretched by it | every shell |
| `Sounds.qml`, `sounds/` | the sound of each action, a file each (`sounds/make.py` makes them) | Dial-E, Droplet, Spotlight, Settings |
| `Colors.qml` | the theme's colours, read from the current scheme and followed live, by M3's names | Dial-E, Droplet, Spotlight, Settings |
| `AiGlow.qml` | the light round whatever the AI is working in, after Google's way with Gemini: a sharp front edge with a tail that spreads out runs round it while it thinks, laps it once with the answer, then goes out; dots in its colours fill part of the box (All shells → AI glow) | Droplet, Spotlight, Settings, Guide, NixOS Manager; copied into Free Hand's overlay, in its own repo (docs/screen-ai.md): copy a change there too |
| `Soften.qml` | a picture blurred, for what glass sees behind it | Droplet, Puffy |
| `shaders/` | the shaders of the glow, Droplet's glass (`dropglass`), Puffy's glass and squircle corners (`puffyglass`, `squircle`, `squirclecut`), the blur (`soften`) and Wallpaper Maker's hills. Qt loads the `.qsb` beside each: after an edit, also of a `.glsl` they include, run `quickshell/scripts/build-shaders.sh` and commit both. Dial-E's own are in `quickshell/primitive/shaders` | Droplet, Puffy, the apps |
| `GameMode.qml` | Hyprland's game mode, one switch for every shell | Dial-E, Droplet, Spotlight |
| `WifiNets.qml`, `BtDevices.qml` | the Wi-Fi networks and Bluetooth devices, and what picking one does | Settings, Puffy's control centre |
| `settings/FocusRing.qml` | the ring round what the keyboard is on | Dial-E, Droplet |
| `keynav.js` | the arrow keys: from one control to the nearest, and scrolling | Puffy's panels, the clock's dialog, the apps |
| `RollText.qml` | a number whose digits roll over to the next one | the desktop widgets |
| `ContentFade.qml` | what a container holds: in once the container is there at its size, gone before it goes (`ContentFade on opacity {}`) | every shell and app (Puffy's panels through `PanelFade`) |
| `About.qml` | the About card: the three shells' mascots, each with its line and its secret | every shell |
| `PolkitDialog.qml` | the administrator's password, when an app asks for it: the shell that runs is the session's polkit agent | every shell |
| `Tray.qml` | the tray icons of running apps, and their menus | Dial-E, Droplet (Puffy draws its own row) |
| `Sound.qml` | the speakers and microphones, each app's own volume, a player's repeat | every shell |
| `Finder.qml`, `finder.js` | sums (`=12*4`), the web (`/web`) and files (`./name`) from a launcher's search | every shell |
| `Looks.qml` | the wallpapers there are, putting one on (with the transition of Settings → Theme) and the presets of the whole look, which `omniformis preset` (`scripts/parts/presets.py`) keeps and puts back | the desktop, Puffy, Settings |
| `LookPreview.qml` | a preset as a small desktop: its wallpaper with its widgets where they stand, in its own colours, shapes and surface | Settings (All shells → Presets), the desktop's menu and edit mode |
| `Notifs.qml` | the notifications, kept and grouped | Dial-E, Droplet |
| `keycapture.js` | recording a shortcut | Puffy, Settings |
| `<app>/icon.svg` | the app's icon: one of the M3E shapes in a colour of its own. Its `.desktop` file names it by its full path, and Guide shows it (`art` in `guide/features`) |
| `desktop/` | what is on the wallpaper in every shell: the widgets, the icons and folders, the album art, the right-click menu, the edit mode (with the wallpapers and their search, `wallsearch.js`), and what they keep (places, notes, timers) | every shell |
| `overview/` | every workspace at once with its windows: out of Puffy's pill, or in the middle of the screen (`OverviewPopup.qml`) | every shell |
| `screenshot/` | the screenshot tool | Dial-E, Droplet |

A QML file linked into a folder for the first time also goes in that folder's `qmldir`, or it
isn't found.

`desktop/`'s files are linked in `puffy/desktop`, `overview/`'s in `puffy/windows` and `screenshot/`'s in `quickshell/screenshot`, because the
first two are drawn with Puffy's theme and parts and the last with Dial-E's: the other shells reach them through
their `puffy` and `dial-e` links. (A link per file, not one to the folder: Quickshell would look for their
`../theme` next to this folder, and not watch what it can't find.) The Settings app's Widgets page sets the
widgets, its All shells page the screenshot tool.

What goes where: anything every shell shows or obeys is here, and on a page of the Settings app that
is every shell's (Theme, All shells, Widgets). A shell's folder and its page hold only what is its own. What an app here already does (the
clipboard, emoji, screen time, the shortcuts, the theme, switching shell) has no second copy in a shell.

## Apps of their own

Each runs as its own Quickshell instance, whichever shell runs, or none, and can't take a shell
down. All but Settings take their look from it through a `settings` link.

| Folder | What it does | Opened by |
|---|---|---|
| `settings/` | every setting of the desktop: Hyprland, the theme, the shells, the system and the apps ([its README](settings/README.md)) | `scripts/settings [place]`, Super + , |
| `nixos/` | NixOS Manager: build and update the flake in `~/Nixos`, packages, sources (NUR, another nixpkgs, any flake), options, Discover, Home Manager, generations, unused apps | `scripts/nixos [page]` |
| `screentime/` | how long each app had you today | `scripts/screentime` |
| `emoji/` | pick an emoji and it's copied | `scripts/emoji`, Super + . |
| `clipboard/` | pick something you copied and it's copied again | `scripts/clipboard`, Super + V |
| `guide/` | what's in OmniFormis: the shells, the apps, every shortcut and setting, how it's made, and a search that can ask the local AI ([its README](guide/README.md)) | `scripts/guide [page]`, Super + F1 |
| `wallmaker/` | Wallpaper Maker: draws layered hills live from settings (colours, shape, sun or moon, stars, mist), or from words through the local AI, and keeps them as wallpapers at any size ([its README](wallmaker/README.md)) | `scripts/wallmaker` |
| `lens/` | Circle to search: draw round something on the screen, then look it up, copy or translate its words, or copy it | `scripts/lens`, Super + Shift + X |
| `omniaction/` | what to do with the file you copied, as a ring round the pointer | Super + X (`scripts/parts/omniaction.py`) |
