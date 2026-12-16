#!/usr/bin/env bash

hyprctl reload;

if command -v python3 >/dev/null 2>&1; then
    python3 /home/boing/Dotfiles/scripts/dotfiles steam
fi

# the shell that runs (Dial-E, Puffy or Droplet), restarted through the switcher
"$(dirname "$(readlink -f "$0")")/shell" restart
