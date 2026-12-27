# The Arch package

`omniformis-dotfiles-git` installs what the desktop needs, the `omniformis` CLI and the lyrics fetcher. Each
user then runs `omniformis-dotfiles-setup`, which gets the dotfiles into `~/Dotfiles` and links them.
`dotfiles install` reads its two lists of packages too, so a new dependency goes in `PKGBUILD` and nowhere else.

It builds what is on `main`, so merge before you upload.

## After changing PKGBUILD

`.SRCINFO` is what the AUR reads. Make it again, on Arch (`makepkg`) or on NixOS (from the pacman package):

```bash
cd ~/Dotfiles/aur
# Arch
makepkg --printsrcinfo > .SRCINFO
# NixOS
nix shell nixpkgs#pacman -c sh -c 'makepkg --config "$(dirname "$(command -v makepkg)")/../etc/makepkg.conf" --printsrcinfo' > .SRCINFO
```

A new commit in the dotfiles needs no upload: the package takes the newest when it's built. A change to
`PKGBUILD` does, with `pkgrel` one higher.

## Uploading it to the AUR

It needs an AUR account, and Arch has closed sign-ups for now (December 2026). Once there is one, make a key and
paste what the second line prints into **SSH Public Key** on your account's page there:

```bash
ssh-keygen -t ed25519 -f ~/.ssh/aur -C aur
cat ~/.ssh/aur.pub
```

The first upload makes the package. The name and e-mail git has for you show on its page:

```bash
git clone -c core.sshCommand="ssh -i ~/.ssh/aur" ssh://aur@aur.archlinux.org/omniformis-dotfiles-git.git ~/aur-omniformis
cd ~/aur-omniformis
cp ~/Dotfiles/aur/PKGBUILD ~/Dotfiles/aur/.SRCINFO ~/Dotfiles/aur/omniformis-dotfiles.install .
git add -A
git commit -m "What changed"
git push origin HEAD:master
```

Later uploads are the same from `cd` on.
