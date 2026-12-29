# shared

What more than one shell uses, one copy of each, and the apps that run beside any shell.

A shell can't import above its own folder, so each links what it needs next to the QML that uses
it. Edit the files here; every shell picks the change up.

## Linked into the shells

| File | What it is | Linked in |
|---|---|---|
| `Shared.qml` | the settings every shell shares (Settings app → All shells): Do not disturb, the font, the music's stretch, the liquid glass (`glass*`), Reduce motion, the action sounds, the AI and its glow, automations, the mascot, OmniAction's menu, the lock screen's time and date. Kept in `~/.local/state/dotfiles-shared.json` | every shell, Settings |
| `Mascot.qml` | the mascots (Dial-E, Puffy, Droplet) | their shells, Settings |
| `SmoothText.qml`, `SymbolIcon.qml` | words and icons (Material Symbols Rounded), smooth at any size | every shell, Settings |
| `m3shapes.js` | the 35 M3 Expressive shapes and their measuring | every shell, Settings |
| `SpringValue.qml` | a number that moves like a spring | Droplet, Spotlight, Puffy's mascot, Settings (Dial-E has its own, which follows its Bounce setting) |
| `CanvasOverview.qml` | the Infinite layout's zoom out (`qs ipc call canvas toggle`) | every shell |
| `Cava.qml`, `music.js` | what's playing, as cava hears it, and a shape stretched by it | every shell |
| `Sounds.qml`, `sounds/` | the sound of each action, a file each (`sounds/make.py` makes them) | Dial-E, Droplet, Spotlight, Settings |
| `AiGlow.qml` | the light round whatever the AI is working in, after Google's way with Gemini: a sharp front edge with a tail that spreads out runs round it while it thinks, laps it once with the answer, then goes out; dots in its colours fill part of the box (All shells → AI glow) | Droplet, Spotlight, Settings, Guide, NixOS Manager; copied into Free Hand's overlay, in its own repo (docs/screen-ai.md): copy a change there too |
| `Soften.qml` | a picture blurred, for what glass sees behind it | Droplet, Puffy |
| `shaders/` | the shaders of the glow, Droplet's glass (`dropglass`), Puffy's glass and squircle corners (`puffyglass`, `squircle`, `squirclecut`), the blur (`soften`) and Wallpaper Maker's hills. Qt loads the `.qsb` beside each: after an edit, also of a `.glsl` they include, run `quickshell/scripts/build-shaders.sh` and commit both. Dial-E's own are in `quickshell/primitive/shaders` | Droplet, Puffy, the apps |
| `GameMode.qml` | Hyprland's game mode, one switch for every shell | Dial-E, Droplet, Spotlight |
| `WifiNets.qml`, `BtDevices.qml` | the Wi-Fi networks and Bluetooth devices, and what picking one does | Settings, Puffy's control centre |
| `settings/FocusRing.qml` | the ring round what the keyboard is on | Dial-E, Droplet |

A QML file linked into a folder for the first time also goes in that folder's `qmldir`, or it
isn't found.

Puffy's desktop widgets are in every shell too: Dial-E, Droplet and Spotlight reach them through a `puffy`
link (`puffy/desktop/DesktopWidgets.qml`), and the Settings app's Widgets page sets them.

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
