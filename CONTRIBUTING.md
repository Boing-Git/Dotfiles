# 🤝 Contributing to OmniFormis

First off, thank you for considering contributing to OmniFormis, my desktop! Your help in making this environment better and more performant is greatly appreciated.

## 🛠️ How to Contribute

1. **Fork the repository** to your own GitHub account.
2. **Clone the project** to your local machine.
3. **Create a branch** for your specific feature or fix (`git checkout -b feature/cool-new-script`).
4. **Commit your changes** (`git commit -m 'Add a cool new script'`).
5. **Push to your branch** (`git push origin feature/cool-new-script`).
6. **Open a Pull Request** against my `main` branch.

## 🎯 What I'm Looking For

* **Bug fixes** for the existing Hyprland (Lua) or Quickshell (QML) configurations.
* **Performance enhancements** for existing scripts and automation tools.
* *Note: Please avoid submitting entirely new color schemes or themes unless discussed and approved in an Issue first.*

## 📐 Helpful Guidelines

It would be incredibly helpful if you could try to follow these general guidelines when submitting code. Because this setup is highly modular, sticking to these patterns makes it much easier for me to maintain and update the modules down the road!

* **File Structure:** It helps a lot to keep things modular. If you are adding a feature to Hyprland or Quickshell, it's best to place it in its respective module folder (e.g., `hypr/modules/` or `quickshell/controlcenter/`) rather than combining it all into one large file. What more than one shell uses goes in `shared/`, another program's config in `config/` (the README's Repository Structure shows the rest).
* **Coding Style:** Try to match the existing indentation, formatting, and syntax conventions of the file you are editing.
* **Comments:** It's super helpful to include comments! Try to follow the same style of block comments or inline explanations found in the rest of the repository so things remain easy to read.
* **Theming Engine:** If your changes involve the UI, please try to hook them into the existing `Material 3 Expressive` dynamic theming engine instead of hardcoding colors. This ensures your additions switch themes seamlessly!

## 🏷️ Versions

Releases are tagged `vX.YZ`, always with two decimals (`v0.40`, `v0.41`), and counted by what someone using OmniFormis notices, not by lines changed:

* **+0.01, a little change:** a fix, a tweak, clearer wording, one more setting on a page that exists. `v0.41` → `v0.42`.
* **+0.10, a feature:** something new you'd tell people about (a new app, page or shell feature). The last digit goes back to 0: `v0.47` → `v0.50`.
* **+1.00, a break:** something you have to redo or move by hand (reinstall, a setting moved, a shell removed). Both decimals go back to 0: `v0.93` → `v1.00`.
* After `.x9`, a little change rolls into the next tenth: `v0.19` → `v0.20`.
* **v1.00** is the first release a fresh install (NixOS or Arch) runs without fixing anything by hand.

Each release says in a line per change what you'll see, newest first. Pushing a `v*` tag builds the `omniformis` binary and attaches it with `install.sh` (`.github/workflows/rust.yml`), so `releases/latest` always has both.

The early releases were renamed to this scheme in December 2026: Beta → `v0.10`, v2 → `v0.20`, v2.1 → `v0.21`, v2.11 → `v0.22`, v2.12 → `v0.23`, v2.13 → `v0.24`, v2.5 → `v0.30`, v2.51 → `v0.31`, v3 → `v0.40`.

## 🐛 Found a Bug?

If you find a bug in the setup, please open an Issue first and include:
* Your OS version and environment details.
* The specific error message or unexpected behavior.
* Detailed steps to reproduce the issue.
