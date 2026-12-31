#!/usr/bin/env bash
# Starts the installer on a fresh computer: gets git, then OmniFormis into ~/Dotfiles, and runs
# its own installer (scripts/install, which is `omniformis install` from then on).
#
#   curl -fsSL https://raw.githubusercontent.com/Boing-Git/Dotfiles/main/scripts/install.sh | bash
#   ... | bash -s -- --dry-run    what it would do, changing nothing: not even the clone, when
#                                  ~/Dotfiles isn't there yet
set -euo pipefail

installer=("$HOME/Dotfiles/scripts/install" "$@")
# (without the old versions of every file, which git gets when you look at one: 8 MB, not 220)
get='[ -e ~/Dotfiles ] || git clone --filter=blob:none https://github.com/Boing-Git/Dotfiles ~/Dotfiles'

. "${OS_RELEASE:-/etc/os-release}"
case " ${ID:-} ${ID_LIKE:-} " in
    *" nixos "*) system=nixos ;;
    *" arch "*) system=arch ;;
    *)
        echo "OmniFormis installs on NixOS and on Arch Linux (and what is based on it), not on ${PRETTY_NAME:-this system}. Nothing was changed." >&2
        exit 1 ;;
esac
# a dry run changes nothing, and cloning into ~/Dotfiles would be a change: say it, and stop there.
# (With ~/Dotfiles already there, the installer's own dry run says the rest, in full.)
case " $* " in
    *" --dry-run "*)
        [ -e "${installer[0]}" ] || { echo "would clone OmniFormis into ~/Dotfiles, then run: omniformis install $*"
                                     echo "Dry run: nothing was changed."; exit 0; } ;;
esac
case $system in
    nixos)
        # (a new NixOS has no git, and the rebuild needs it too)
        command -v git >/dev/null || exec nix-shell -p git --run "$get && exec bash $(printf '%q ' "${installer[@]}")" ;;
    arch)
        command -v git >/dev/null || sudo pacman -Sy --needed --noconfirm git ;;
esac
eval "$get"
[ -e "${installer[0]}" ] || git -C ~/Dotfiles pull --ff-only          # a copy from before it
exec bash "${installer[@]}"
