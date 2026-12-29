# Keyboard layout and vim keys

## The layout

One setting for the whole desktop: Settings → Hyprland → **Keyboard layout**, or

```sh
omniformis hypr set KeyboardLayout 'us(colemak_dh)'
```

It is an XKB layout with its variant in brackets; two with a comma between them (`us(colemak_dh),us`)
are switched with Alt + Shift. Every app and the lock have it at once, the login screen and the
consoles after a rebuild (`nixosModules.keyboard`).

## Vim keys stay in place

Vim was made for QWERTY: h j k l lie under one hand there, and nowhere else. With **Vim keys stay in
place** on (`VimKeysInPlace`, the default), a command is where QWERTY has it, whatever your layout
types there. On Colemak-DH, m n e i move. Text you type, what f, t and r take, and searches are in your
own layout.

`omniformis vim-keys` sets it up. It runs at login, after every change of Hyprland's settings, and when
you switch between two layouts. It reads the layout by key code from XKB, so any layout works.

| Where | How |
|---|---|
| Neovim | `langmap`, from `~/.local/state/dotfiles-vim-keys/langmap`; an open Neovim follows |
| VSCodium, Code, Antigravity, with the [vim extension](https://github.com/VSCodeVim/Vim) 1.29 or newer | `vim.langmap` in settings.json, and h j k l o gg G in lists such as the file tree in keybindings.json; an open window follows |
| Moving windows | the four Vim keys (Settings → Hyprland), when a new layout puts them elsewhere. They stay if you chose your own, or if another shortcut has the new ones (on QWERTY, Super + L locks): it says which |

`omniformis vim-keys show` tells what is set, `omniformis vim-keys langmap 'us(dvorak)'` prints another
layout's map, for any other editor that has vim's langmap.

**Ctrl combinations go by the letter** (Ctrl + D is the key that types d): neither vim nor the
extension maps those. `:` is where QWERTY has it too, right of l with Shift.

**Your own remaps for Colemak have to go**, or keys are moved twice: `vim.normalModeKeyBindings` and
the like in VSCodium that turn n into j, and `noremap n j` in Neovim.

### VSCodium set up by Nix

If Home Manager writes VSCodium's settings, they are read-only and `omniformis vim-keys` says so. Then:

```nix
imports = [ inputs.omniformis.homeManagerModules.vim-keys ];
```

It adds the same to `programs.vscode.profiles.default`, at each rebuild, for the first layout.

## The mouse from the keyboard

| Keys | What |
|---|---|
| Ctrl + Alt + arrows | move the cursor: a tap is a nudge, held it speeds up; two arrows go slanting |
| Ctrl + Alt + Return | click; hold it and move the cursor to drag |
| Super + Ctrl + Alt + arrows | scroll |
| Super + Ctrl + Alt + Return | right-click |

They work in every shell and layout. Change them, or give the middle click a key, in Settings →
Shortcuts (Mouse from the keyboard). The app under the cursor gets a plain click, without the Ctrl and Alt you hold.

The keys are bound in `hypr/modules/mousekeys.lua`. `scripts/mouse-keys` is the pointer they move, a virtual
one that needs nothing installed; its speeds are at the top of the file. It starts with the first key and goes
after ten minutes without one.
