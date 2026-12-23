# Guide

An app that says what's in these dotfiles, how to use it and how it works. It runs beside any
shell, or none.

    scripts/guide [home | shells | apps | keys | map | hood | ask | feature/ID | ask/WORDS]

## Where its facts come from

Only the feature catalog is written by hand. Everything else is read out of the file that owns it,
so a new shortcut or setting shows up by itself. `scripts/parts/guide.py` reads them all into one JSON
file (`~/.cache/dotfiles-guide/index.json`), and again when one of the files changes.

| What | From |
|---|---|
| Shortcuts | `omniformis hypr binds --json` (`hypr/modules/keybinds.lua`), and which shells answer each one (their IPC targets and `binds.lua`) |
| Settings | the Settings app's own lists and `schema.js`, `omniformis hypr / qs list --json`, Dial-E's `Prefs` and Advanced |
| Apps | `shared/*/dotfiles-*.desktop` |
| Commands, AI tools, folders | `dotfiles --help`, `dotfiles tools list`, the README's structure |
| Docs | each heading of the README and the other notes |
| The running shell, what's new, automations | `scripts/shell list`, `git log`, `dotfiles automate list` (read when the window opens or comes forward) |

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
- `icon`: a Material Symbol, shown on a shape when there's no `picture`.
- `words`: what people might call it that `say` doesn't.
- `keys`: names in `keybinds.lua`.
- `open`, what *Try it* does: `ipc` (the shell, or `any`; the target; the function; its arguments),
  `command` (after `dotfiles`), or `key` (does what that shortcut does).
- `settings`: `place`, `place/tab` or `place/tab/words`, as `scripts/settings` takes it.
- `order`: a shell's main features first (1, 2, 3…); the rest go by name.

`scripts/tests/guide-catalog.test.py` fails when one of these points at something that isn't there.
Pictures are 16:9, 1120 px wide at most.

## Files

`shell.qml` is the window, where you are, and doing things; a page is `*Page.qml`; `facts.js` turns
the index into what the pages and the search show; `search.js` is the search. The components are the
Settings app's (`settings` links there), and so are its settings (`settings/GuideSettings.qml`).
Tests: `guide.test.py` (the facts, the AI against a stand-in), `guide-search.test.js`,
`guide-catalog.test.py`.
