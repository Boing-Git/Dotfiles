#!/usr/bin/env bash
# Starts the installer on a fresh computer: gets git, then these dotfiles into ~/Dotfiles, and runs
# their own installer (scripts/install, which is `dotfiles install` from then on).
#
#   curl -fsSL https://raw.githubusercontent.com/Boing-Git/Dotfiles/main/scripts/install.sh | bash
set -euo pipefail

installer=("$HOME/Dotfiles/scripts/install" "$@")
# (without the old versions of every file, which git gets when you look at one: 8 MB, not 220)
get='[ -e ~/Dotfiles ] || git clone --filter=blob:none https://github.com/Boing-Git/Dotfiles ~/Dotfiles'

. "${OS_RELEASE:-/etc/os-release}"
case " ${ID:-} ${ID_LIKE:-} " in
    *" nixos "*)
        # (a new NixOS has no git, and the rebuild needs it too)
        command -v git >/dev/null || exec nix-shell -p git --run "$get && exec bash $(printf '%q ' "${installer[@]}")" ;;
    *" arch "*)
        command -v git >/dev/null || sudo pacman -Sy --needed --noconfirm git ;;
    *)
        echo "These dotfiles install on NixOS and on Arch Linux (and what is based on it), not on ${PRETTY_NAME:-this system}. Nothing was changed." >&2
        exit 1 ;;
esac
eval "$get"
[ -e "${installer[0]}" ] || git -C ~/Dotfiles pull --ff-only          # dotfiles from before it
exec bash "${installer[@]}"
