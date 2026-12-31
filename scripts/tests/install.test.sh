#!/usr/bin/env bash
# omniformis install, in empty home folders: the links, a second run, and both systems with stand-ins
# for everything that would change the computer. bash scripts/tests/install.test.sh
set -u
here=$(cd "$(dirname "$0")/../.." && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail() { [ ! -s "$tmp/out" ] || tail -n 25 "$tmp/out"; echo "FAIL: $1"; exit 1; }

printf 'ID=arch\nPRETTY_NAME="Arch Linux"\n' >"$tmp/arch"
printf 'ID=cachyos\nID_LIKE=arch\n' >"$tmp/cachyos"
printf 'ID=nixos\nPRETTY_NAME="NixOS"\n' >"$tmp/nixos"
printf 'ID=ubuntu\nID_LIKE=debian\nPRETTY_NAME="Ubuntu 24.04"\nHOME_URL="https://search.example"\n' >"$tmp/ubuntu"

# the stand-ins: each writes down how it was called
mkdir "$tmp/bin"
stub() { printf '#!/usr/bin/env bash\necho "%s $*" >>"$CALLS"\n%s\n' "$1" "${2:-}" >"$tmp/bin/$1"; chmod +x "$tmp/bin/$1"; }
# (sudo with its approval: -v gives it, -k takes it away, -n never asks)
stub sudo 'case "$*" in "-n true") [ -e "$TICKET" ] ;; -v) touch "$TICKET" ;; -[kK]) rm -f "$TICKET" ;; "-n -v") ;; *) "$@" ;; esac'
stub pacman '[ "$1" != -T ] || { shift; printf "%s\n" "$@"; exit 127; }'      # nothing is there yet
stub yay 'for a; do [ "$a" != cbonsai ] || exit 1; done'                       # one name is gone
stub hyprpm '[ "$1" != add ] || { read -r a && [ "$a" = y ]; }'           # it asks before it adds
for c in systemctl nixos-rebuild nix chsh usermod codium fc-list fc-cache; do stub $c; done
stub cargo 'echo "$RUSTUP_TOOLCHAIN" >/dev/null'
stub curl 'exit 22'                                                            # offline
stub rm 'case "$*" in *Papirus*) ;; *) exec /bin/rm "$@" ;; esac'
stub id '[ "$1" = -u ] && echo 1000 || echo "$ME"'
stub getent 'echo "$ME:x:1000:1000::/home:/bin/bash"'
[ -x /bin/rm ] || sed -i "s|/bin/rm|$(command -v rm)|" "$tmp/bin/rm"
export CALLS="$tmp/calls" TICKET="$tmp/ticket" ME=someone PATH="$tmp/bin:$PATH"
unset HYPRLAND_INSTANCE_SIGNATURE XDG_CONFIG_HOME XDG_DATA_HOME NIXOS_FLAKE DOTFILES_PULLED

# a new home with these dotfiles in it, as they are now
new_home() {
    export HOME="$tmp/home-$1"; mkdir -p "$HOME/Dotfiles"; : >"$CALLS"
    (cd "$here" && git ls-files -z -co --exclude-standard | xargs -0 cp -a --parents -t "$HOME/Dotfiles" 2>/dev/null)
    git -C "$HOME/Dotfiles" init -q && git -C "$HOME/Dotfiles" add -A && git -C "$HOME/Dotfiles" -c user.name=t -c user.email=t@t commit -qm t
}
run() { OS_RELEASE="$tmp/$1" "$HOME/Dotfiles/scripts/dotfiles" install "${@:2}" >"$tmp/out" 2>&1 </dev/null; }
called() { grep -qF -- "$1" "$CALLS"; }

# the command is there, and says what it does without doing it
new_home help
run arch --help || fail "no help"
grep -q -e "--apps" "$tmp/out" || fail "the help is empty"
run arch nonsense && fail "a wrong word was taken"
[ ! -s "$CALLS" ] && [ ! -e ~/.config ] || fail "asking for help changed something"

# a system it doesn't know: said, and nothing touched
run ubuntu && fail "installed on Ubuntu"
grep -q "not on Ubuntu 24.04" "$tmp/out" && [ ! -e ~/.config ] || fail "Ubuntu wasn't turned away"
rm -rf ~/Dotfiles
OS_RELEASE="$tmp/ubuntu" bash "$here/scripts/install.sh" >"$tmp/out" 2>&1 && fail "the starter went on on Ubuntu"
[ ! -e ~/Dotfiles ] || fail "the starter fetched the dotfiles on Ubuntu"
# a dry run through the starter, with no dotfiles yet: it says the clone, and doesn't make it
OS_RELEASE="$tmp/arch" bash "$here/scripts/install.sh" --dry-run >"$tmp/out" 2>&1 || fail "the starter's dry run stopped"
grep -q "would clone OmniFormis into ~/Dotfiles" "$tmp/out" && [ ! -e ~/Dotfiles ] || fail "the starter's dry run cloned"

# a dry run: the whole plan, and nothing done -- no password, no packages, no links, no downloads
new_home dry
mkdir -p ~/.config/hypr && echo mine >~/.config/hypr/hyprland.conf
run arch --dry-run || fail "the dry run stopped"
grep -q "would keep your old $HOME/.config/hypr as $HOME/.config/hypr.bak-" "$tmp/out" || fail "the dry run doesn't say what it would keep"
grep -q "would link $HOME/.config/quickshell" "$tmp/out" || fail "the dry run doesn't say what it would link"
grep -q "would bring the system up to date" "$tmp/out" || fail "the dry run hides the system update"
grep -q "Dry run: nothing was changed" "$tmp/out" || fail "the dry run doesn't say so"
[ -z "$(grep -v '^id ' "$CALLS")" ] || fail "the dry run called something: $(cat "$CALLS")"
[ "$(cat ~/.config/hypr/hyprland.conf)" = mine ] && [ ! -e ~/.config/quickshell ] &&
    [ ! -e ~/.config/color-schemes ] && [ ! -e ~/.local ] || fail "the dry run changed the home folder"
run arch links --dry-run || fail "the links dry run stopped"
grep -q "would link" "$tmp/out" && [ -z "$(grep -v '^id ' "$CALLS")" ] && [ ! -e ~/.config/quickshell ] || fail "the links dry run did something"
run nixos --dry-run || fail "the NixOS dry run stopped"
grep -q "has to load OmniFormis" "$tmp/out" && [ -z "$(grep -v '^id ' "$CALLS")" ] || fail "the NixOS dry run did something"
run arch restore --dry-run || fail "restore with nothing to restore stopped"
grep -q "Nothing to restore" "$tmp/out" || fail "restore doesn't say there is nothing"

# links, in a home that has a Hyprland config of its own
new_home links
mkdir -p ~/.config/hypr && echo mine >~/.config/hypr/hyprland.conf
run cachyos links || fail "links failed"
guide=~/.local/state/dotfiles-guide/settings.json
grep -q '"start": true' $guide && grep -q '"login": true' $guide || fail "the Guide won't open at the first login"
[ "$(cat ~/.config/hypr.bak-*/hyprland.conf)" = mine ] || fail "the old Hyprland config is gone"
for l in hypr quickshell matugen spicetify wezterm fish cava btop fastfetch starship.toml; do [ -e ~/.config/$l ] || fail "~/.config/$l isn't there"; done
dead=$(find -L ~/.config ~/.local ~/Dotfiles/{quickshell,puffy,droplet,shared,config,spicetify} -type l -not -path '*/.bak*' 2>/dev/null)
[ -z "$dead" ] || fail "links that lead nowhere: $dead"
[ "$(readlink -f ~/.local/bin/dotfiles)" = "$HOME/Dotfiles/scripts/dotfiles" ] || fail "no dotfiles command"
grep -q "^Exec=$HOME/Dotfiles/scripts/settings" ~/.local/share/applications/dotfiles-settings.desktop || fail "Settings isn't in the launcher"
grep -rq /home/boing ~/.local/share/applications && fail "a launcher entry names another home folder"
called sudo && fail "links asked for a password"
before=$(find ~/.config ~/.local | sort)
run cachyos links || fail "a second time failed"
[ "$before" = "$(find ~/.config ~/.local | sort)" ] || fail "a second time changed something"
# (a home that has the dotfiles already isn't a first start)
rm $guide; run cachyos links; [ ! -e $guide ] || fail "the Guide opens again on a computer that had the dotfiles"
# restore: the kept Hyprland config back, the OmniFormis link kept beside it, and a file
# made since left alone with its backup
mkdir -p ~/.config/btop.bak-20000101-000000 && echo old >~/.config/btop.bak-20000101-000000/btop.conf
rm ~/.config/btop && mkdir ~/.config/btop && echo new >~/.config/btop/btop.conf
run cachyos restore --dry-run || fail "the restore dry run stopped"
grep -q "would restore .*/hypr.bak-.* -> $HOME/.config/hypr" "$tmp/out" || fail "the restore dry run doesn't say what it would put back"
grep -q "left $HOME/.config/btop alone" "$tmp/out" || fail "the restore dry run would take a file made since"
[ -L ~/.config/hypr ] && [ "$(cat ~/.config/hypr.bak-*/hyprland.conf)" = mine ] || fail "the restore dry run moved something"
run cachyos restore || fail "restore stopped"
[ "$(cat ~/.config/hypr/hyprland.conf)" = mine ] || fail "the old Hyprland config wasn't put back"
[ -L ~/.config/hypr.omniformis-* ] || fail "the OmniFormis link wasn't kept"
[ "$(cat ~/.config/btop/btop.conf)" = new ] && [ -e ~/.config/btop.bak-20000101-000000 ] || fail "restore took a file made since"
grep -q "were not undone" "$tmp/out" || fail "restore doesn't say what it doesn't undo"

# everything, on Arch: what the package lists, and one name that is gone doesn't stop the rest
new_home arch
run arch --apps || fail "the installer stopped"
for p in $(. "$here/aur/PKGBUILD"; echo "${depends[@]}"); do grep -q "^pacman -S .*[ ]$p\( \|$\)" "$CALLS" || fail "$p wasn't installed"; done
for p in $(. "$here/aur/PKGBUILD"; printf '%s\n' "${optdepends[@]%%:*}") spotify; do grep -q "^yay -S .*[ ]$p\( \|$\)" "$CALLS" || fail "$p wasn't installed"; done
grep -q "Not installed.*: cbonsai$" "$tmp/out" || fail "it doesn't say what is missing"
called "cargo install --locked --path $HOME/Dotfiles/scripts/omniformis" && called "scripts/lyrics_tool" || fail "the programs weren't built"
[ -e ~/.config/hypr ] || fail "not linked"
called "hyprpm update" && fail "hyprpm can do nothing before Hyprland runs"
called "sudo systemctl enable bluetooth" || fail "Bluetooth stays off"
called "enable NetworkManager" && fail "NetworkManager was on already"
: >"$CALLS"
HYPRLAND_INSTANCE_SIGNATURE=x run arch && called "hyprpm add" && called "hyprpm enable hyprglass" || fail "no glass from inside Hyprland"
# the password: asked once, the approval dropped at the end, and nothing left running
asked() { grep -cx "sudo -v" "$CALLS"; }
gone() { [ ! -e "$TICKET" ] && ! pgrep -f "$HOME/Dotfiles/scripts/install" >/dev/null; }
[ "$(asked)" = 1 ] || fail "it asked for the password $(asked) times"
gone || fail "the approval, or what renews it, is still there"
# newer dotfiles are there: it starts again as the new one, and still asks once
new_home behind
git clone -q "$HOME/Dotfiles" "$tmp/newer" && echo "# newer" >>"$tmp/newer/scripts/install"
git -C "$tmp/newer" -c user.name=t -c user.email=t@t commit -qam newer
git -C "$HOME/Dotfiles" remote add origin "$tmp/newer" && git -C "$HOME/Dotfiles" fetch -q
git -C "$HOME/Dotfiles" branch -q -u "origin/$(git -C "$HOME/Dotfiles" branch --show-current)"
run arch --no-apps || fail "it stopped after getting newer dotfiles"
tail -n 1 ~/Dotfiles/scripts/install | grep -q "# newer" || fail "it didn't get the newer dotfiles"
[ "$(asked)" = 1 ] && gone || fail "getting newer dotfiles made it ask $(asked) times"
# the network: NetworkManager from the next start on, unless something else runs it
stub systemctl 'case $1 in is-enabled) exit 1 ;; list-unit-files) echo "$UNITS" ;; esac'
new_home alone
UNITS= run arch --no-apps && called "sudo systemctl enable NetworkManager" || fail "nothing runs the network, and NetworkManager stays off"
new_home networkd
UNITS="systemd-networkd.service enabled enabled" run arch --no-apps || fail "it stopped at another network service"
called "enable NetworkManager" && fail "two network services at once"
grep -q "runs on systemd-networkd, so" "$tmp/out" || fail "it doesn't say why NetworkManager stays off"
stub systemctl
# without the password: nothing installed
new_home refused
cp "$tmp/bin/sudo" "$tmp/sudo" && stub sudo exit\ 1
run arch && fail "it went on without the password"
called "pacman -S" && fail "it installed without the password"
mv "$tmp/sudo" "$tmp/bin/sudo"
new_home bare
run arch || fail "the installer stopped without the apps"
called spotify && fail "it installed Boing's own apps unasked"
called chsh && fail "it changed the login shell unasked"
run arch --no-apps || fail "the old --no-apps stopped"
called spotify && fail "--no-apps installed Spotify"

# NixOS: a config that is there stays as it is
new_home nixos
mkdir ~/Nixos && echo '    omniformis.url = "path:x";' >~/Nixos/flake.nix
run nixos || fail "NixOS stopped"
[ "$(ls ~/Nixos)" = flake.nix ] || fail "it wrote into ~/Nixos"
called "nix --extra-experimental-features nix-command flakes flake update omniformis --flake $HOME/Nixos" || fail "the flake keeps the old dotfiles"
called "sudo nixos-rebuild switch --flake $HOME/Nixos" || fail "no rebuild"
[ -e ~/.config/color-schemes/current/starship.toml ] || fail "no colour schemes"
[ ! -e ~/.config/hypr ] || fail "it linked what Home Manager links"
# someone else's NixOS without one: Boing's isn't for them
new_home other
run nixos || fail "NixOS without a flake stopped"
[ ! -e ~/Nixos ] && ! called nixos-rebuild || fail "it rebuilt someone else's NixOS as Boing's"
# Boing's new computer: its own disks go into the flake
new_home boing
ME=boing
stub nixos-generate-config 'echo "# these disks"'
real=$(command -v git)
stub git 'case "$1" in clone) mkdir -p "$3/hosts/nixos"; echo "# old disks" >"$3/hosts/nixos/hardware-configuration.nix" ;; *) exec '"$real"' "$@" ;; esac'
run nixos || fail "Boing's NixOS stopped"
[ -e /etc/nixos/hardware-configuration.nix ] || grep -q "these disks" ~/Nixos/hosts/nixos/hardware-configuration.nix || fail "the flake kept another computer's disks"
called "sudo nixos-rebuild switch --flake $HOME/Nixos#nixos" || fail "no rebuild of the new flake"

# the AUR's page and its helpers read .SRCINFO, not the PKGBUILD: the same packages in both
said() { sed -n "s/^\t$1 = //p" "$here/aur/.SRCINFO"; }
[ "$(said depends)" = "$(. "$here/aur/PKGBUILD"; printf '%s\n' "${depends[@]}")" ] &&
    [ "$(said optdepends)" = "$(. "$here/aur/PKGBUILD"; printf '%s\n' "${optdepends[@]}")" ] ||
    fail "aur/.SRCINFO is behind aur/PKGBUILD: aur/README.md says how to make it again"

echo "install: ok"
