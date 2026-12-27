# Guide

An app that says what's in OmniFormis, how to use it and how it works. It runs beside any
shell, or none.

    scripts/guide [home | start | shells | apps | keys | map | hood | ask | video | feature/ID | ask/WORDS]

## Where its facts come from

Only the feature catalog is written by hand. Everything else is read out of the file that owns it,
so a new shortcut or setting shows up by itself. `scripts/parts/guide.py` reads them all into one JSON
file (`~/.cache/dotfiles-guide/index.json`), and again when one of the files changes.

| What | From |
|---|---|
| Shortcuts | `omniformis hypr binds --json` (`hypr/modules/keybinds.lua`), and which shells answer each one (their IPC targets and `binds.lua`) |
| Settings | the Settings app's own lists and `schema.js`, `omniformis hypr / qs list --json`, Dial-E's `Prefs` and Advanced |
| Apps | `shared/*/dotfiles-*.desktop` |
| Commands, AI tools, folders | `omniformis --help`, `omniformis tools list`, the README's structure |
| Docs | each heading of the README and the other notes |
| The running shell, what's new, automations | `scripts/shell list`, `git log`, `omniformis automate list` (read when the window opens or comes forward) |

## Adding a feature

One file in `features/`, named by its `id`:

```json
{
  "id": "droplet-search",
  "name": "Search arc",
  "shells": ["droplet"],
  "kind": "feature",
  "icon": "search",
  "say": "Just type: a search bar bends round the circles on offer…",
  "words": "find type",
  "keys": ["DialAppsBind"],
  "open": { "ipc": ["droplet", "apps", "toggle"] },
  "settings": "droplet/settings/Edge",
  "files": ["droplet/SearchArc.qml"],
  "picture": "docs/media/guide/droplet-search.jpg",
  "see": ["droplet-apps"]
}
```

- `shells`: the ones that have it; `[]` is every shell.
- `kind`: `feature`, or `app` for the Apps page (with `app`, its folder in `shared/`).
- `job`: what it's for, where other shells do the same in their own way (`Opening apps`): the overview
  video compares those side by side.
- `icon`: a Material Symbol, shown on a shape when there's no `picture`.
- `words`: what people might call it that `say` doesn't.
- `keys`: names in `keybinds.lua`.
- `open`, what *Try it* does: `ipc` (the shell, or `any`; the target; the function; its arguments),
  `command` (after `omniformis`), or `key` (does what that shortcut does).
- `settings`: `place`, `place/tab` or `place/tab/words`, as `scripts/settings` takes it.
- `order`: a shell's main features first (1, 2, 3…); the rest go by name.

`scripts/tests/guide-catalog.test.py` fails when one of these points at something that isn't there.
Pictures are 16:9, 1120 px wide at most.

## What only some shells can do

Shells → Not in every shell, from `differences.json`: `in` has the shells that can, `how` to get to it there and the
`file` it's in. Bring something to another shell and add that shell here; once every shell can, take the row
out. The overview video shows the list too.

## The overview video

Home → Overview video, `omniformis guide video`, or `qs ipc -p shared/guide call guide video "" false` (a
shell's id for only that one; `true` records your screen): what the shells do differently, side by side,
then every feature, out of the same catalog, so a new feature is in the next one. It's saved in your Videos.

`film.py plan` lists the scenes. Guide draws a card of words for each (`Film.qml`, `FilmCard.qml`), so
it has your theme, font and mascots. `film.py make` puts them together with ffmpeg. With *Record my
screen* it also starts each shell on an empty workspace, opens what has an `open` that can close by itself
and records it with wf-recorder; the rest, and what fails, shows its picture or its icon. Your shell, workspace
and Do not disturb are put back, also when it's stopped.

## The first start

`StartPage.qml`: what a fresh install lacks, in the order it's needed: the keyboard layout, the network, Bluetooth, a web browser.
`scripts/install` writes `"login"` and `"start"` into Guide's settings when a home gets the dotfiles for the first
time, so it opens at the first login, once; `scripts/guide start` opens it again. `Basics.qml` keeps the state and
the jobs, which `scripts/parts/basics.py` does: as root with your password on stdin, on after the window is closed,
and with the network put back if NetworkManager can't take over. On NixOS only the layout and which
browser is yours can be set here; for the rest it says what is on and where that's set.

## Files

`shell.qml` is the window, where you are, and doing things; a page is `*Page.qml`; `facts.js` turns
the index into what the pages and the search show; `search.js` is the search. The components are the
Settings app's (`settings` links there), and so are its settings (`settings/GuideSettings.qml`).
Tests: `basics.test.py` (the first start, on a made-up computer), `guide.test.py` (the facts, the AI against a stand-in), `guide-search.test.js`,
`guide-catalog.test.py`, `guide-film.test.py`.
