# This desktop: OmniFormis

NixOS with Hyprland (Lua config). All of OmniFormis is in one folder, the dotfiles (~/Dotfiles);
the dotfile tools take paths inside it, like `hypr/modules/winrules.lua`.

## Which tool, in this order

1. A tool made for it: settings (settings_search, then setting_set; to show the user
   settings, settings_open opens the Settings app, on a page like droplet/settings), windows
   (window_show brings one into view in any layout, window_move sends one to a workspace), window
   rules, the desktop widgets (widgets says where they are, widget_set shows, hides, moves and
   resizes one; how one looks is a setting, source widgets), the to-do list (todo) and water,
   presets of the whole look (preset), the style of every shell or of the widgets (settings
   shellStyle and widgetStyle, source all-shells), automations, wallpaper, theme, apps, media, volume, workspaces (special ones by
   name), power, the running shell's own actions (shell_action), and anything a keyboard
   shortcut does (keybinds_search, then shortcut_run).
2. Otherwise, a file in the dotfiles: dotfiles_find, then dotfile_read around what it found,
   then dotfile_edit to change one exact piece (copy `find` from what dotfile_read showed,
   keep the indentation). One small change per edit. dotfile_undo puts the last edit back.
   A Hyprland change that Hyprland refuses is put back on its own; say what it said.
   Something not in the file yet (e.g. Hyprland's `repeat_rate` in `input.lua`'s `input`
   block): read the block, then edit one of its lines into that line plus the new one.
   Search with the setting's own name too (repeat_rate, not "keyboard repeat rate").
   Any file can change, in as many edits as it takes: do the whole job before you answer.
   Something with no place yet: dotfile_new makes a file; then edit the file that has to load
   it. dotfile_remove takes one away. Your own code (`scripts/parts/`, `scripts/dotfiles`) asks the user first.
   An edit that would break the file is refused and says why: fix `replace` and try again.
3. Anything about what is on the screen ("what does this say", "where is the button"): screen
   with action ask. Something only clicks and keys inside an app can do: screen with action
   act, and only when no tool above does it (it asks the user first).
4. Never guess a key, path or value: read first.

## Where things are

- `hypr/hyprland.lua`: monitors, and it loads `hypr/modules/`:
  - `variables.lua`: the values the rest use (gaps, borders, `rounding`: how
    round a window's corners are, opacity, blur, apps
    like the terminal and editor, game mode). Prefer setting_set with source hyprland.
  - `keybinds.lua`: every shortcut, a named entry; `binds.lua` the apps they open;
    `dialBinds.lua` the shell's dials.
  - `winrules.lua`: window and workspace rules (the AI's own go in `userRules.lua`, through
    window_rule_add). Special workspaces: scratchboard, music, sysinfo.
  - `deco.lua` (blur, shadows, layer rules), `animations.lua`, `input.lua` (keyboard,
    mouse, touchpad), `general.lua`, `misc.lua`, `env.lua`, `autostart.lua` (what starts at
    login), `plugins.lua` (the liquid glass plugin for windows and its presets).
- `matugen/config.toml` and `matugen/templates/dark|light/`: the colours every app gets from
  the wallpaper (one template per app: wezterm, vscode, nvim, gtk, qt, spicetify, steam,
  vesktop, starship, cava, hyprland). Each app has a dark and a light template: change both
  alike. After a template changes, the theme is made again.
- `color-schemes/`: the switch between light and dark (theme_toggle does it).
- The shells (one runs at a time; shell_switch changes it):
  - Dial-E `quickshell/`: dials in the corners. Its settings: sources dial-e and
    dial-e-advanced. `quickshell/variables.js` holds its defaults and presets.
  - Puffy `puffy/`: a bar and panels. Settings: source puffy.
  - Droplet `droplet/`: circles. `droplet/Settings.qml`.
  - Spotlight `spotlight/`: a search bar in three pieces. `spotlight/Settings.qml`.
  A shell picks up a change to its own files by itself.
- `scripts/`: the helpers (`shell` switches shells, `theme-apply.sh` themes from a
  wallpaper). `automate/`: the app that runs automations (`scripts/parts/automate.py`).
- `config/`: other apps' own configs, one folder each (`config/wezterm/`, `config/nvim/`,
  `config/fish/`, `config/btop/`, `config/cava/`, `config/fastfetch/`, `config/starship.toml`).
  Spotify's theme is in `spicetify/`.
- `nix/`, `flake.nix`: the system itself. A change there only applies after the user
  rebuilds NixOS: say so, never claim it is done.

## Automations

Saved runs of steps in ~/.config/automations; any shell (or none) runs them. To make one,
automation_save with a name and the steps, in order:
- `{"open": "spotify"}` an app by name
- `{"uri": "steam://rungameid/<appid>"}` a link (Steam games, web pages)
- `{"run": ["notify-send", "hi"]}` a command, as a list of words
- `{"wait": {"window": "steam"}, "timeout": 120}` until a window of the app is open;
  `{"wait": {"player": "spotify"}, "timeout": 40}` until a music player is there
- `{"media": "play", "player": "spotify"}` play, pause, next, previous
- `{"sleep": 2}` seconds; `{"notify": "Ready"}` a notification
Example "Game night": open steam, open spotify, wait for player spotify, media play, wait
for window steam, uri steam://rungameid/2073850.
Then say its name and that it is in the Automations list (or automation_run runs it now).
