# Wallpaper Maker

Layered hills under a sky, drawn to your settings, whichever shell runs, or none.

    scripts/wallmaker      (or Super + F2, or "Wallpaper Maker" in the launcher)

- **Colours**: ten palettes and your theme's own, each shown on the hills you have now. *New
  colours* mixes five that go together; each one can be typed as #rrggbb too.
- **Hills**: rolling, peaks or dunes; how many, how high, how detailed, and the mist between them.
- **Sky**: a sun or a moon (drag it on the picture), its size and glow, and stars.
- **In words**: with the local AI on (Settings → All shells → Ask the AI), "a foggy night in the
  mountains" becomes the settings for one, which you can go on changing.
- **Save** keeps it in `~/Pictures/Wallpapers` (in `Wallpapers-Bank` if you have that) at your
  screen's size or another, never over an earlier one. **Set as wallpaper** also shows it and takes
  the desktop's colours from it.

Ctrl+R shuffles, Ctrl+S saves, Ctrl+Z and Ctrl+Shift+Z go back and forth.

## Files

| File | What it is |
|---|---|
| `recipes.js` | a wallpaper as a plain object: the palettes, the ranges, shuffling (tested by `scripts/tests/wallmaker.test.js`) |
| `Hills.qml`, `../shaders/hills.frag` | the drawing. Everything is measured by the picture's height, so a recipe looks the same at any size. After an edit run `quickshell/scripts/build-shaders.sh` |
| `shell.qml` | the window; the picture is drawn once more at its full size to be saved |
| `../../scripts/parts/wallmaker.py` | writes the JPEG, sets it, asks the AI (tested by `scripts/tests/wallmaker.test.py`) |

What's on screen is kept in `~/.local/state/dotfiles-wallmaker/recipe.json`.
