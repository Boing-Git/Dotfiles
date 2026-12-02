# shared

QML used by more than one shell, linked into each (a shell can't import above its own folder):

- `Mascot.qml`: the shells' mascots (Dial-E, Puffy, Droplet). Linked as
  `quickshell/primitive/Mascot.qml`, `droplet/Mascot.qml`, `puffy/mascot/Mascot.qml`.
- `SpringValue.qml`: a number that moves like a spring. Droplet's (`droplet/SpringValue.qml`) and
  Puffy's mascot's; Dial-E has its own, which follows its Bounce setting.
- `CanvasOverview.qml`: the Infinite layout's zoom out (`qs ipc call canvas toggle`). Linked as
  `quickshell/`, `puffy/` and `droplet/CanvasOverview.qml`, each listed in its qmldir.

Edit them here; every shell picks the change up.

- `settings/`: the dotfiles' settings app (Hyprland, the theme, the shells and the apps, each with
  its settings and motion). Not linked into the shells: it runs as its own Quickshell instance,
  which each shell opens through `scripts/settings` / `scripts/motion` (see `settings/README.md`).
