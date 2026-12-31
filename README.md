<div align="center">

# OmniFormis

A deeply modular, dynamic, and hardware-accelerated desktop environment built for **NixOS** and **Arch Linux**, leveraging **Hyprland** with **Quickshell**.

![NixOS](https://img.shields.io/badge/OS-NixOS-5277C3?style=for-the-badge&logo=nixos&logoColor=white)
![Arch Linux](https://img.shields.io/badge/OS-Arch_Linux-1793D1?style=for-the-badge&logo=arch-linux&logoColor=white)
![Hyprland](https://img.shields.io/badge/WM-Hyprland-00A9FF?style=for-the-badge&logo=hyprland&logoColor=white)
![Quickshell](https://img.shields.io/badge/Shell-Quickshell-8B5CF6?style=for-the-badge&logo=qt&logoColor=white)

</div>

---

## ✨ Overview

Welcome to OmniFormis! This repository is my whole desktop: Hyprland, three shells to pick from, a settings app for all of it, and the programs around them, on both **NixOS** and **Arch Linux**.

One theming engine based on **Material 3 Expressive** colours everything (the shells, the terminal, GTK and Qt, Spotify and more) from the wallpaper, or from a fixed scheme.

## 🐚 Three Shells, One Desktop

One runs at a time, over the same Hyprland, settings, theme, notifications and local AI. Switch in Settings → All shells, or with `scripts/shell switch <dial-e|puffy|droplet>`.

| Shell | The idea |
|---|---|
| **Dial-E** ([quickshell/](quickshell/)) | Dials in the corners and on the edges of the screen: turn a ring, click what comes to the mark, type to search. Control center, apps, wallpapers, power, a lock screen, a screenshot tool, and looks from solid M3 Expressive to liquid glass |
| **Puffy** ([puffy/](puffy/)) | Panels and pills that grow out of the screen's edge: where OmniFormis began, with a launcher, a notification centre, an overview and desktop widgets |
| **Droplet** ([droplet/](droplet/README.md)) | Everything is a drop. Pull one out of the edge and drag it onto the next: Control center → Wi-Fi → your network |

## 🚀 Key Technologies & Stack

* **Desktop Environment**: [Hyprland](https://hyprland.org/) with [Quickshell](https://outfoxxed.me/quickshell/) (QtQuick/QML-based native Wayland shell with fluid animations)
* **Keyboard Layout**: [Colemak-DH](https://colemakmods.github.io/mod-dh/) with dedicated home-row directional navigation (`m, n, e, i`)
* **Terminal Emulator**: [WezTerm](https://wezfurlong.org/wezterm/)
* **Shell & Prompt**: [Fish](https://fishshell.com/) with [Starship](https://starship.rs/)
* **Editor**: [Neovim](https://neovim.io/) / [Antigravity IDE](https://antigravity.google) / [VS Codium](https://vscodium.com/)
* **Launcher**: each shell has its own (replacing Fuzzel/Rofi)
* **Audio Visualizer**: [Cava](https://github.com/karlstav/cava)
* **System Monitoring**: the Settings app's Task manager, [btop](config/btop/) and nvtop
* **Theming & Color**: [Matugen](https://github.com/InioX/matugen) + Custom `omniformis` Rust CLI tool + Bash Scripts (`color-schemes/set-theme.sh`)
* **Declarative System**: [Nix Flakes & Home Manager](nix/) module integration

## 🌟 Features at a Glance

| | |
|---|---|
| 🎛️ **Live settings** | Every setting applies the moment you change it, no shell restart unless it truly needs one |
| ⚙️ **One settings app** | Hyprland, the theme, the three shells, Wi-Fi, Bluetooth and your apps in one window, whichever shell runs |
| 🤖 **A local AI** | Ask any shell for a change ("make the gaps bigger"): nothing leaves the computer ([docs](docs/assistant.md)) |
| 🪟 **Attached panels** | Puffy's panels fuse into the screen edge with concave inverted corners that stay seamless while morphing |
| 💧 **Liquid glass** | A look of all three shells: surfaces that bend, frost and light up what's behind them |
| 📶 **Wi-Fi & Bluetooth** | Full connect, pair, forget and scan flows with real connection states and error feedback |
| 🔔 **Notifications** | Each shell shows them its own way, from one list that survives switching shells |
| 🎨 **Scheme switcher** | Every colour scheme previews itself, in the active light or dark mode |
| 🖼️ **Wallpaper switcher** | Loading indicators on thumbnails and while a wallpaper is being applied |
| 🦀 **`omniformis` CLI** | Validated, atomic, script-friendly control over every Quickshell and Hyprland variable |
| ⌨️ **Shortcuts** | Click a shortcut, press the keys, done. Full combinations with variables |
| ⌨️ **Colemak-DH** | Home-row navigation across the whole desktop |

### ⚙️ The Settings App

One window for everything (`scripts/settings`, Super + , in every shell). No shell has settings of its own any more. [Its README](shared/settings/README.md) has the details.

* **Hyprland**: every variable, and every animation in its docs with its curve drawn (bezier handles and springs, applied live).
* **Theme**: the colour schemes, light and dark.
* **Dial-E, Puffy and Droplet**: each one's settings, and its springs or curves played in that shell's own example. **All shells** holds what they share: Do not disturb, the AI, Reduce motion, the font, the liquid glass, the action sounds, an equalizer.
* **System**: Wi-Fi, Bluetooth, a task manager, About.
* **Apps**: WezTerm, cava, btop, fastfetch and Starship, written into their own files.
* *Search everything* finds any setting, page or shortcut.

A change never restarts a shell unless it has to:

| Setting | What happens |
|---|---|
| Dial-E, Droplet, what every shell shares | The running shell watches the file, and it applies at once |
| Hyprland | Saved, then a single `hyprctl reload`. The shell keeps running |
| Puffy | Applied at once if a component binds to it, worked out at runtime by [`SettingsApply`](puffy/core/SettingsApply.qml); only the rest reload the shell |

### 📶 Wi-Fi & Bluetooth

* Known and open networks connect with one click; new secured ones ask for a password, which goes to NetworkManager through Quickshell's native API, never onto a command line.
* Live states on every row: *Connecting…*, *Connected*, *Saved*, *Couldn't connect* for Wi-Fi, *Pairing…*, *Paired* and the battery for Bluetooth.
* Forget a network or a device, and see a saved password once sudo says it's you.
* Looking for networks and devices runs while the page is open and stops when you leave it.

### 🪟 Puffy's Panels

* **Attached style**: the panel is square where it meets the screen edge and blends into it through concave **inverted corners**. Framed and floating styles are supported too.
* **No seams while morphing**: a panel and its inverted corners are one outline, drawn by [one shader](shared/shaders/squircle.glsl), so the springy resize never exposes a hairline gap.
* **Squircle corners**: *Corner curve* (Settings → Puffy) shapes every corner, the panels' and those of what's in them, from a circle's arc to nearly square.
* **Liquid glass** (Settings → Puffy → Quick & presets → Shell style; windows have their own, under Settings → Hyprland → Window design): the panels bend, frost and light up the wallpaper and the windows behind them. How the glass looks is under Settings → All shells.
* **Black and white parts**: *Inner component colours* turns the tiles, sliders and buttons to one ink, while the panels keep the scheme's colour.
* **Content stays inside**: Launcher, Power Menu, Scheme Switcher, notification popup and Polkit dialog clip their content to the panel, even mid-animation.
* **Quick & presets** (Settings → Puffy): save the whole look (wallpaper, scheme, panel settings) and put it back in one click.

### 🔔 Puffy's Notification Center

* Notifications are synced into the list incrementally, so existing cards keep their identity: new ones scale and fade in, dismissed ones scale and fade out, and the rest glide into place.
* Swipe a card away or click it. Both take the same collapse-and-remove path.
* The empty state and the action bar fade in and out with the list.

### 🎨 Puffy's Colour Scheme Switcher

* Each tile is painted with the scheme's own surface and shows its **primary, secondary and tertiary** swatches, so you see the result before applying it.
* Follows the active light or dark mode and refreshes when you toggle it. The active scheme is detected automatically and badged.
* Live incremental search, animated tile add and remove, hover and press feedback, and Colemak-DH keyboard navigation.

### 🖼️ Puffy's Wallpaper Switcher

* Every thumbnail shows a **loading indicator** until its image has decoded.
* A second indicator runs while a wallpaper is applied and its colours are generated.

### 🕒 Puffy's Clock Pill

* **Always Visible**: pinned, with screen margin reserved by an exclusive LayerShell strut ([ClockStrut.qml](puffy/panels/ClockStrut.qml)).
* **Dodge Windows**: watches window geometry on the active workspace and slides away when a window overlaps it.
* **Auto Hide**: tucks into the edge and returns when you hover it.
* Works from any edge: Top, Bottom, Left or Right.

### 🦀 The `omniformis` CLI

Every Quickshell and Hyprland variable is scriptable, validated and safe to call from several places at once.

```bash
omniformis qs set panelOpacity 0.8          # typed and validated
omniformis qs toggle gameMode               # flip a boolean
omniformis hypr set KeyboardLayout 'us(colemak_dh)'
omniformis hypr get vimkeys --json
omniformis qs list --json | jq              # machine-readable
omniformis theme set material-you dark      # hot-swap scheme and mode
omniformis bezier save my-curve             # preset names are sanitised
```

* **Typed values**: numbers, booleans, strings and JSON arrays are checked against the variable's type. Bad input exits with a clear error instead of corrupting a config.
* **Safe writes**: atomic file replacement plus a lock, so parallel calls from the UI never clobber each other.
* **Script-friendly**: `--json` output, clean pipe handling, `toggle`, and negative values just work.
* **Portable**: `OMNIFORMIS_DOTFILES` relocates the checkout, and `OMNIFORMIS_NO_SIDE_EFFECTS=1` disables shell and Hyprland restarts for tests and scripting.
* **Template filters** for alpha, lightening, darkening and saturation in theme templates.

### ⌨️ Shortcuts

Every keybind is one named entry in [`hypr/modules/keybinds.lua`](hypr/modules/keybinds.lua) holding its **whole combination**, modifiers and key together, instead of just a key.

```lua
TermBind          = "$MM + T",
WindowCloseBind   = "$MM + Q",
ScrollMoveLeftBind = "$MM + $left",
WorkspaceGoBind   = "$MM + {n}",       -- one bind per number, 0 to 9
SuspendBind       = "$MM + $TM + L",
```

**Record a shortcut**

Open *Shortcuts* in the Settings app, click a shortcut and press the keys you want.

* Modifiers appear live as you hold them, and the first real key completes the combination.
* Hyprland is switched to a quiet submap while you record, so even shortcuts that are already bound can be captured. It always switches back, with a watchdog in case the app ever dies mid-recording.
* Media and hardware keys (`XF86AudioPlay`, volume, brightness) are recognised, and any other key is recorded by its hardware code.
* `Esc` keeps the old keys, `Backspace` turns the shortcut off.

**Variables**

* `$MM`, `$SM`, `$TM` and `$QM` stand for the Main, Second, Third and Fourth modifiers set in `variables.lua`. Change a modifier once and every shortcut that uses it follows.
* `$left`, `$right`, `$up` and `$down` are the directional keys: the home row while `vimkeys` is on (`VimLeftKey`, `VimDownKey`, `VimUpKey`, `VimRightKey`), the arrow keys otherwise.
* Any other string in `variables.lua` can be used as `$name`, and `{n}` is filled in by the workspace and tab binds.
* While recording, modifiers are stored as variables automatically. A mouse combination (`mouse_up`, `mouse:272`) goes in with `omniformis hypr set`.
* Empty means disabled.

**Checked before you commit**

* Unknown variables, missing keys and more than one key are rejected.
* Shortcuts that resolve to the same keys are flagged on the page, so clashes are easy to spot. Layout shortcuts only count while their layout is active.

```bash
omniformis hypr binds                       # every shortcut, resolved, with clashes marked
omniformis hypr binds --json                # the same for scripts
omniformis hypr set TermBind '$MM + Return' # validated like the UI
omniformis hypr get TermBind
```

**Declaratively (Nix)**

Only for Hyprland's config on its own, copied in without a checkout (no `dotfilesDir`). With one, `keybinds.lua` is what counts.

```nix
programs.omniformis.hyprland.binds = {
  TermBind = "$MM + Return";
  WindowCloseBind = "$MM + $TM + Q";
  SuspendBind = "";                # disabled
};
```

Shortcuts you do not list keep their defaults, and the categories and comments the Settings app reads stay intact.

### ⌨️ Colemak-DH Layout & Home-Row Navigation

* **Home-row directions** everywhere: `m` = Left, `n` = Down, `e` = Up, `i` = Right for window focus, column shifting, layout cycling and the shell's own grids and lists. The four keys are variables (`VimLeftKey` and friends).
* **Conflict-free binds**: what the home row displaced sits elsewhere (`MusicWorkspaceBind` on `Z`, `FilesBind` on `P`), and `F` still maximizes.
* Ships with `KeyboardLayout = "us(colemak_dh)"` in `hypr/modules/variables.lua` (also in the Settings app). For a QWERTY toggle on `Alt + Shift`, make it `us(colemak_dh),us`.
* **Vim keys that stay in place** on any layout, in Neovim, VSCodium's vim extension and for moving windows: they go by key code, not by letter ([docs](docs/keyboard.md)).

### ⚡ Puffy's App Launcher

* **Fuzzy scoring** that prioritises prefixes, word boundaries, camel-case capitals and consecutive matches.
* **Shadow-key model syncing** keeps typing instant, even with large app lists.
* **One row of cards** for the apps and every tool: scroll, drag or flick it, point at a card, or walk it with the arrows or the home row. A card you rest on turns over to say more.
* **Tools**: `/` lists them. Ask Puffy (`/ask`), automations (`/run`), clipboard history with image previews (`/clipboard`), emoji (`/emoji`), web search (`/web`), sums (`=25 * 4`) and files (`./name`).

### 🎨 Wallpaper Palette Engine

Every shell themes through [theme-apply.sh](scripts/theme-apply.sh): matugen with this repo's templates, one run at a time, the newest request winning. Settings → Theme picks the kind of scheme (tonal spot, rainbow, fruit salad…), starts it from the wallpaper or a colour you make, and keeps the result as a theme of your own. Its Auto lets the wallpaper choose the scheme:

* **Median saturation analysis** in [auto_scheme_matugen.sh](scripts/auto_scheme_matugen.sh) classifies wallpapers correctly, including dark or monochrome ones with tiny neon accents.
* **Histogram accent extraction** pulls the most vibrant colours through a 16-colour quantisation, keeping accents punchy on dark and OLED themes.
* **Automatic Material 3 scheme choice** among `expressive`, `vibrant`, `fidelity`, `monochrome`, `neutral` and `tonal-spot`.

### 🎮 Steam Game Library

* [extract_steam_games.py](scripts/parts/steam.py) recursively reads `libraryfolders.vdf` across every mounted drive and Steam root.
* Banners are discovered and cached for Puffy's Game Library.

### ❄️ Nix Module

* `programs.omniformis` links the desktop into place, with an `enable` switch per part, and installs the CLI and what the shells call.
* The shells, Hyprland and matugen are linked straight to your checkout (`dotfilesDir`), so an edit or a change in Settings works at once, with no rebuild. The other apps' configs are copied in at each rebuild.
* `nixosModules.keyboard` gives the login screen and the consoles Hyprland's keyboard layout; `nixosModules.freehand` is the screen AI's service ([Free Hand](https://github.com/Boing-Git/free-hand-linux/tree/dotfiles), docs/screen-ai.md).

### 💻 Old ThinkPads & Low-Spec Mode

The same config runs on an NVIDIA desktop and on a 2011 ThinkPad. `LowSpec` in [`variables.lua`](hypr/modules/variables.lua) (also in the Settings app, under General) defaults to `"auto"`, which turns it on for machines with 4 or fewer CPU threads or 6 GB of RAM or less. `"on"` and `"off"` override it. Hyprland decides in [`hardware.lua`](hypr/modules/hardware.lua) and Quickshell follows live.

| | In low-spec mode |
|---|---|
| Hyprland | No blur, shadows or liquid glass, opaque windows, 8-bit output without colour management |
| Quickshell | Opaque panels, no wallpaper mask or audio visualizer, 4× instead of 32× multisampling on layers |

On every machine:

* NVIDIA environment variables and the software cursor only apply when the NVIDIA driver is loaded, so Intel and AMD keep hardware video decoding and a hardware cursor.
* The shell reacts to setting changes instead of polling for them ten times a second.
* The brightness keys, including a laptop's `XF86MonBrightness` keys, drive the backlight with `brightnessctl` and fall back to DDC/CI.

**Minimum GPU**: Hyprland needs OpenGL ES 3.0. On ThinkPads that means Sandy Bridge graphics (X220, T420) or newer. The X201, T410, X200 and older only reach OpenGL ES 2.0 and can't start Hyprland at all.

---

## 🛠️ Installation

OmniFormis lives in `~/Dotfiles`: the shells run from it. One command sets up both systems:

```bash
curl -fsSL https://raw.githubusercontent.com/Boing-Git/Dotfiles/main/scripts/install.sh | bash
```

It gets OmniFormis and runs `omniformis install`, which you can run again whenever something is missing: it adds only that, and keeps whatever was in the way of a link as `<name>.bak-<time>`.

* **Arch Linux**, and what is based on it (EndeavourOS, CachyOS): it asks for your password once, brings the system up to date and installs everything the desktop needs. For my own apps too (Spotify, VSCodium, virtual machines, …), put ` -s -- --apps` after `bash`. At the first login the Guide opens by itself, asks for your keyboard layout, gets you online, turns Bluetooth on and installs the web browser you pick.
* **NixOS**: the desktop comes from your own system flake, with the module in the next section. My flake is for my computer, so only a user called `boing` gets it, and a `~/Nixos` that is there keeps its config: only its `flake.lock` moves to this OmniFormis, before the rebuild.
* **Any other distribution**: it says so, and changes nothing.
* **Look first**: add ` -s -- --dry-run` and it says everything it would do — the system update, the packages, every link and what each one would keep as `<name>.bak-<time>` — and changes nothing, not even the clone when `~/Dotfiles` isn't there yet. `omniformis install links --dry-run` and `--apps --dry-run` work the same way.
* **Put things back**: `omniformis install restore` returns the newest `<name>.bak-<time>` each link replaced, keeping the OmniFormis link itself as `<name>.omniformis-<time>`. A file you made yourself since is left alone. Packages, services and the colour schemes are not undone. `restore --dry-run` says it first.

### ❄️ Nix Flake / Home Manager

If you are using NixOS or Home Manager, OmniFormis provides a convenient Nix module that you can import into your system flake to declaratively configure Quickshell and Hyprland!

**1. Add OmniFormis to your flake inputs:**
```nix
{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    omniformis.url = "github:Boing-Git/Dotfiles";
  };
  
  # ...
}
```

**2. Clone the repository to `~/Dotfiles`, and import the module into your Home Manager configuration:**
```nix
{ inputs, ... }: {
  imports = [ inputs.omniformis.homeManagerModules.default ];

  programs.omniformis = {
    enable = true;
    # your checkout: the shells run from it, and Settings writes into it
    dotfilesDir = "/home/you/Dotfiles";

    quickshell.enable = true;
    hyprland.enable = true;
    matugen.enable = true;
    starship.enable = true;

    # any of the apps' configs
    wezterm.enable = true;
    fish.enable = true;
    # btop, cava, nvim, nvtop, fastfetch, nwg-look, qt5ct, qt6ct, qtengine, spicetify
  };
}
```

**3. Copy the colour schemes, which stay writable (matugen writes the wallpaper's colours there):**
```bash
cp -r ~/Dotfiles/color-schemes ~/.config/color-schemes
ln -sf ~/.config/color-schemes/gruvbox-medium/dark/* ~/.config/color-schemes/current/
```

Hyprland's variables and shortcuts are the files in [`hypr/modules/`](hypr/modules/): set them in the Settings app or with `omniformis hypr set`.

To work on the `omniformis` CLI, `nix develop` (or `nix-shell`) gives you Cargo and Rust.

### 🧰 Arch Linux, Step by Step

The same with a package, which pacman can update and remove. It isn't in the AUR yet, so build it from here:

1. **Clone the repository**:
   ```bash
   sudo pacman -S --needed git base-devel
   git clone https://github.com/Boing-Git/Dotfiles ~/Dotfiles
   ```

2. **Build and install the package** in [`aur/`](aur/PKGBUILD): the `omniformis` CLI, the lyrics fetcher and everything the desktop needs, all of it from Arch's own repos:
   ```bash
   cd ~/Dotfiles/aur && makepkg -si
   ```
   What single parts use is optional, and pacman lists it.

3. **Link it into place**:
   ```bash
   omniformis-dotfiles-setup
   ```
   It links every config into `~/.config`, keeps what was there as `<name>.bak-<time>`, fetches the fonts you don't have, adds the apps to your launcher and starts on Gruvbox until the first wallpaper colours the desktop.

### 🔄 Updating

```bash
omniformis update
```

It takes the newest version (your own uncommitted changes stay), reloads Hyprland, and on NixOS asks before it rebuilds if your system is behind. On Arch, run `omniformis install links` after it: it links anything new or moved.

### 📦 Dependencies

[`aur/PKGBUILD`](aur/PKGBUILD) is the list: `depends` is what the desktop needs, `optdepends` what a single part uses. On NixOS the module and your flake bring them.

* **Desktop**: `hyprland`, `hypridle`, `quickshell` (0.3 or newer), `qt6-declarative`, `matugen` (4), `awww`, `cava`, `jq`, `lua`, `python`
* **Sound, screen, network**: `pipewire`, `wireplumber`, `playerctl`, `brightnessctl`, `ddcutil`, `networkmanager`, `bluez`
* **Clipboard and screenshots**: `wl-clipboard`, `cliphist`, `grim`, `slurp`, `satty`, `imagemagick`, `hyprpicker`
* **Terminal**: `wezterm`, `fish`, `starship`, `eza`, `btop`, `fastfetch`
* **Fonts & icons**: [Google Sans Flex](https://fonts.google.com/specimen/Google+Sans+Flex), Google Sans Code and Rubik (`omniformis install links` fetches these three), `ttf-material-symbols-variable`, `ttf-space-mono-nerd`, `papirus-icon-theme`, `googledot-cursor-theme`

## 🎨 Architecture & Modules

This repository avoids monolithic configuration files. Every component is meticulously split into clean, logical modules:

### The shells
Each is a Quickshell (QML) project of its own: [quickshell/](quickshell/) (Dial-E), [puffy/](puffy/), [droplet/](droplet/README.md). `scripts/shell` starts, restarts and switches them, and carries the keybinds' calls to whichever runs.

### [What they share](shared/README.md)
The shared settings, mascots, icons, sounds and springs in [shared/](shared/README.md), one copy linked into each shell, next to the apps that run beside any of them: Settings, NixOS Manager, Screen Time, Emoji, Clipboard, OmniAction (Super + X on a copied file), Circle to search (Super + Shift + X), Wallpaper Maker (layered hills in your colours) and Guide (Super + F1), which shows what's in OmniFormis, every shortcut and setting, and how each part works, and makes an overview video of all of it (`omniformis guide video`).

### One command
`omniformis` is every part of OmniFormis as one command. (`dotfiles`, its old name, still works.) On its own it lists everything, in groups; `omniformis help NAME` tells how one is used, and in fish Tab completes them.

| Type | What happens |
|---|---|
| `omniformis settings`, `omniformis guide` | the Settings app, or the Guide to all of this (`omniformis guide open start`: the first start again) |
| `omniformis shell switch droplet` | another desktop shell |
| `omniformis update` | the newest version, and the NixOS rebuild if it's needed |
| `omniformis ask "make the gaps bigger"` | the local AI does it |
| `omniformis automate run game-night` | one of your automations |
| `omniformis screentime today` | how long each app had you |
| `omniformis check` | every test there is, before a push |
| `omniformis publish` | each app's own repo on GitHub, brought up to date from here |

The apps with a repo of their own: [NixOS Manager](https://github.com/Boing-Git/nixos-manager), [Screen Time](https://github.com/Boing-Git/screen-time), [Emoji](https://github.com/Boing-Git/emoji-picker), [Clipboard](https://github.com/Boing-Git/clipboard-history), [Wallpaper Maker](https://github.com/Boing-Git/wallpaper-maker) and [OmniAction](https://github.com/Boing-Git/omniaction). They are copies: change them here.

### 🌈 Dynamic Color Engine
The `color-schemes/` directory acts as the brain for system-wide color coordination. Using `set-theme.sh` and the Rust CLI, changing a scheme instantly updates:
* The shells and their apps, and Hyprland's borders
* GTK & Qt applications (via `qt5ct`, `qt6ct`, `nwg-look`)
* WezTerm, Starship, Neovim, cava, VSCodium, Vesktop, OBS and Steam
* Spotify (via imperative `spicetify` hooks)

#### Generating a New Theme
The `omniformis` CLI makes a fixed theme for every app from two palettes, one light and one dark: copy [`template_light.qml`](color-schemes/template_light.qml) and [`template_dark.qml`](color-schemes/template_dark.qml) (Gruvbox's), change the colours, and:

```bash
omniformis theme generate color-schemes/template_light.qml color-schemes/template_dark.qml
```
*The comment on the first line (`// Gruvbox Dark Medium`) names the theme; "light" and "dark" are left out of it.*

## 📁 Repository Structure

```text
~/Dotfiles/
├── quickshell/      Dial-E, the dial shell
├── puffy/           Puffy, the panel shell
├── droplet/         Droplet, the circle shell
├── shared/          what the shells share, and the apps: settings, nixos, screentime, emoji, clipboard, omniaction, lens, guide, wallmaker
├── hypr/            Hyprland (Lua): hyprland.lua and its modules/
├── matugen/         the templates that colour every app
├── color-schemes/   the colour schemes, the one in use (current/) and set-theme.sh
├── config/          the other apps' configs: btop, cava, fastfetch, fish, nvim, nvtop, nwg-look, qt5ct, qt6ct, qtengine, wezterm, starship.toml
├── spicetify/       Spotify's theme
├── plymouth/        the boot animation (docs/plymouth.md)
├── scripts/         every command behind `omniformis`, its Rust CLI, the tests
├── automate/        desktop automations kept as JSON files
├── nix/             the Home Manager module, the CLI's package, the keyboard module
├── aur/             the Arch package, and how to upload it to the AUR
└── docs/            guides, design-language/ (the M3 Expressive library, for reference), media/
```

Tests: `scripts/check` runs them all at once: `scripts/tests/` (each file runs on its own too), `automate/tests/`, and `cargo test` in `scripts/omniformis/`.

## 🙏 Credits
- **Sensu: One-Hand Controls** by **Piyush M.** ([Google Play](https://play.google.com/store/apps/details?id=com.piyush.pie)): Dial-E's Sensu design (Settings → Dial-E → Design → Preset: Sensu) takes its look from Sensu's pie of controls: the control center's tiles and inner ring become slices of a pie, one quiet surface with the picked slice in colour, and the volume and brightness become sliders round the pie's rim. Sensu's design is Piyush M.'s; no code or artwork of theirs is used.

## 📜 License
Distributed under the GNU General Public License v3.0 (GPLv3) (see individual sub-directories for specific licensing details where applicable).