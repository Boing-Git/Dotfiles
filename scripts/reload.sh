#!/usr/bin/env bash

here=$(dirname "$(readlink -f "$0")")
hyprctl reload;

if command -v python3 >/dev/null 2>&1; then
    python3 "$here/dotfiles" steam
fi

# the shell that runs (Dial-E, Puffy, Droplet or Spotlight), restarted through the switcher
"$here/shell" restart
