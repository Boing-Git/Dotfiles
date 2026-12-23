# automate

Small desktop automations, kept as JSON files: open apps, wait until a window or a media player
is there, play music, open links (`steam://rungameid/…`), run commands. One Python file with no
dependencies, so it works under any shell, bar or keybind daemon, and on any compositor.

```sh
automate list                       # what there is
automate run game-night             # one JSON line per step, as it goes
automate run game-night --dry-run   # what it would do
automate save focus '{"name": "Focus", "steps": [{"open": "vscodium"}, {"media": "pause"}]}'
```

Automations live in `~/.config/automations/<id>.json` (or `$AUTOMATIONS_DIR`). The format and
every step are described at the top of `automate.py`; `examples/game-night.json` opens Steam and
Spotify, plays Spotify, waits for Steam's window, opens THE FINALS' library page and starts it.

## Install

- Nix: `nix profile install ~/Dotfiles#automate`, or `inputs.<dotfiles>.packages.x86_64-linux.automate`
  in a NixOS or Home Manager config. Either puts `automate` on your `PATH`.
- Anything else: copy `automate.py` anywhere on your `PATH`. Nothing else is needed.

## Use it anywhere

- a Hyprland bind: `bind = SUPER, G, exec, automate run game-night`
- sway / i3: `bindsym $mod+g exec automate run game-night`
- a Quickshell, Waybar or eww button: run `automate list --json` for the list (each has
  `id`, `name`, `icon`, `steps` and `says`, what each step does), and `automate run <id>`,
  reading its JSON lines (`{"step": 2, "of": 8, "doing": "Opening spotify"}`, then
  `{"done": true}` or `{"done": false, "error": "…"}`) to show how far it has got.

What it uses when it's there: `gtk-launch` (apps by their desktop entry), `xdg-open`, `playerctl`,
`notify-send` (else D-Bus through `busctl`), and `hyprctl`, `swaymsg` or `niri` to see windows
(without them a window wait looks for a process).

## In these dotfiles

Dial-E's Automations control, Puffy's launcher (`/run`), Droplet's Automations circle, and the
AI in all three ("run game night", "make an automation that…"), behind one switch (Settings →
All shells → Automations). They run `scripts/parts/automate.py` from this folder, so a change here is live at
once, with no rebuild.

## Development

```sh
python3 automate/tests/test_automate.py     # no display or network needed
nix build ~/Dotfiles#automate               # runs them too
```
