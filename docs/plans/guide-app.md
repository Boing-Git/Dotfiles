# Plan: Guide, an app that explains the whole dotfiles

A brief for whoever builds it. It covers what to build, where the facts come from, the steps in
order, and how to know it's done. Each step leaves every shell and app working. Start at the
first unticked step in todo.txt (task 59).

## What it is

An M3 Expressive app, `shared/guide`, opened with `omniformis guide`, "Guide" in the launcher, or a
keybind. It answers four questions about this desktop:

1. **What's here?** The three shells, every app, every feature, each in plain words with a picture.
2. **How do I use it?** The keys, the gestures, and where its settings live, with a button that
   goes there.
3. **How does it work?** The files behind it, what it calls, and what it depends on.
4. **What can I ask?** A search over all of it, plus the local AI for questions the search can't
   answer.

Guide has a page of its own in the Settings app (Settings → Guide), as every app does.

**The rule that matters most:** Guide never holds a fact that the repo already states somewhere
else. Keys come from `keybinds.lua`, settings from the Settings app's own lists, and commands from
`omniformis --help`. The only hand-written part is a small feature catalog, and a test fails when
that catalog points at something that no longer exists. Without this rule the guide goes stale
within a week, as the README did.

## Where each fact comes from

| Fact | Source (already exists) | How Guide reads it |
|---|---|---|
| Every shortcut, resolved, with clashes | `hypr/modules/keybinds.lua` | `omniformis hypr binds --json` |
| Hyprland's variables and their help | `hypr/modules/variables.lua` | `omniformis hypr list --json` |
| Every setting of every shell, with help | `shared/settings/schema.js`, `CommonSettings.qml`, `DialSettings.qml`, `DropletSettings.qml`, Puffy's via `omniformis qs list --json` | a new `omniformis guide index` that dumps them (see step 2) |
| Settings places, for deep links | `shared/settings/shell.qml` → `places` | `scripts/settings <place[/tab]>` |
| The apps | `shared/*/dotfiles-*.desktop` | read the files |
| CLI commands | `scripts/dotfiles --help` | parse the help, or add `--json` |
| What the AI can do | `scripts/parts/tools.py` | `omniformis tools list` |
| Automations | `~/.config/automations` | `omniformis automate list` |
| Shells' IPC (what can be opened from outside) | `IpcHandler` blocks in each shell | the index step greps `target:` / `function` |
| Docs | `README.md`, `shared/README.md`, `droplet/README.md`, `docs/*.md` | Markdown, split by heading |
| What's new | `git log` | last 30 commits' subject lines |
| Which shell runs now | `scripts/shell` | `scripts/shell current` (add it if missing) |

## The hand-written part: the feature catalog

`shared/guide/features/*.json`, one file per feature, around 60 to start. Example:

```json
{
  "id": "droplet-chains",
  "name": "Chains of drops",
  "shells": ["droplet"],
  "kind": "gesture",
  "say": "Pull a drop out of the edge and drag it onto the next: Control center → Wi-Fi → your network.",
  "keys": [],
  "open": { "ipc": ["droplet", "center", "toggle"] },
  "settings": "droplet",
  "files": ["droplet/Tree.qml", "droplet/shell.qml"],
  "picture": "docs/media/guide/droplet-chains.png",
  "see": ["droplet-search", "droplet-clock"]
}
```

- `keys` names entries of `keybinds.lua` (such as `QsPowerMenuBind`), never raw combinations, so a
  rebinding shows up in Guide on its own.
- `settings` is a Settings place, checked against `places`.
- `open` is an IPC call or an `omniformis` command. A **Try it** button runs it.
- `scripts/tests/guide-catalog.test.py` fails if any key name, place, file, picture, IPC target
  or `see` id doesn't exist. Run it in CI with the other tests.

**Starting list.** Mine the READMEs and todo.txt (each DONE task is usually one feature):
- Dial-E: the dials, control center, apps, wallpapers, power, lock, screenshot, curved search,
  arrange mode, onboarding, presets, Sensu design.
- Droplet: chains, OSD drops, clock, search arc, music stretch, shapes, notifications.
- Puffy: panels, launcher, notification centre, clock pill, overview, widgets, game library.
- Every shell: the AI, sounds, Reduce motion, game mode, low-spec mode, equalizer, the Infinite
  layout.
- Apps: Settings, NixOS Manager, Screen Time, Emoji, Clipboard, OmniAction.
- System: theming, wallpaper effects, the music wallpaper, dictation, Free Hand, automations,
  Plymouth, Colemak-DH, Steam.

## The app

Built from the Settings app's own components (`shared/settings`: `Page`, `NavRail`, `ListRow`,
`Segment`, `SearchBar`, `Tabs`, `Chip`, `Skeleton`, `Snackbar`, `FocusRing`, `Mascot`), linked in
the way `shared/screentime` and `shared/emoji` do it. Window class `dotfiles.guide`. It never
writes a component of its own when Settings has one.

**Rail (places):**
1. **Home**: which shell runs now, "Try these" (three features you haven't opened, from the
   tracking described below), what's new (git log in plain words), and a mascot.
2. **Shells**: Dial-E, Puffy, Droplet. Each one's features as cards, a picture, and **Switch to
   it** (`scripts/shell switch …`, with a confirmation).
3. **Apps**: each app with what it's for, how it opens, and **Open**.
4. **Keys**: every shortcut grouped as `keybinds.lua` groups them, with live clash marks. Clicking
   one goes to Settings → Shortcuts on that row. A filter for "this shell only".
5. **Settings map**: every setting of every shell in one tree, with its help text. Clicking one
   deep-links into Settings. This answers "where was that setting?"
6. **Under the hood**: the folder tree (as in the README), what each folder does, and for each
   feature its files, with **Open in editor** (`$Editor` from `variables.lua`). Also the CLI
   (`dotfiles` commands), the AI's tools and the automations.
7. **Ask**: search first: one index over features, keys, settings, docs and commands, fuzzy and
   instant. Below the results, "Ask the AI" sends the question with the matching index entries as
   context (`omniformis ask`, local Ollama, nothing leaves the computer). Answers cite the feature
   cards they came from.

**Feature card (detail page):** name and shell chips, the picture (or a short looped video), the
sentence, then rows for Keys (live), Settings (deep link), Try it, Files, and See also.

**Search everywhere:** typing on any page opens Search, as in NixOS Manager.

## Guide's own settings (Settings → Guide)

- Show features of: all shells / the running one
- Pictures: on / off (low-spec mode turns them off)
- Ask the AI from Guide: on / off (follows All shells → Ask the AI when that is off)
- Count what I've opened, for "Try these": on / off, plus Forget (`~/.local/state/dotfiles-guide/seen.json`)
- Open Guide on first login: on / off (replaces or calls Dial-E's onboarding, see open questions)
- The Guide shortcut: a row that opens Settings → Shortcuts on `GuideBind`

## Steps

- [x] **1. Skeleton.** `shared/guide/shell.qml` plus links to the Settings components,
  `scripts/guide` (open or focus, as `scripts/screentime` does), `dotfiles-guide.desktop`,
  `omniformis guide` in `scripts/dotfiles`, `GuideBind` in `keybinds.lua` (suggestion: `$MM + F1`),
  and the rail with empty pages. It loads in every shell and with none.
- [x] **2. The index.** `scripts/parts/guide.py index` writes one JSON
  (`~/.cache/dotfiles-guide/index.json`) from every source in the table, and rebuilds when a
  source file is newer. Under a second warm. Test: `scripts/tests/guide.test.py`.
- [x] **3. Keys and Settings map pages**: the generated parts first, since they need no catalog.
- [x] **4. Feature catalog**: the 60 JSON files, the catalog test, and pictures (screenshots from
  the rig at scale 2, into `docs/media/guide/`).
- [x] **5. Shells, Apps and feature cards**, with Try it, deep links, and Switch with confirmation.
- [x] **6. Search**: fuzzy over the index, keyboard first, "Search in Guide" in the bar.
- [x] **7. Ask**: the local AI with index context, sources cited, and a message when Ollama isn't
  running.
- [x] **8. Under the hood**: folders, files, CLI, AI tools, automations.
- [x] **9. Home**: running shell, Try these, what's new.
- [x] **10. Settings → Guide page** (the options above) and Guide in Settings' Search everything.
- [x] **11. Every shell links in**: Dial-E's About, Droplet's seed, Puffy's launcher ("guide …")
  open Guide. Puffy is parked, so that part waits.
- [x] **12. Checks**: M3E pass (`/m3e-ui`), app audit (`/charles-app-audit`), keyboard path on every
  control, Reduce motion respected, light and dark, empty states (no Ollama, no git, no pictures).
  Then add `omniformis publish guide` if wanted.

## Done when

- Every shortcut and setting shown in Guide matches `keybinds.lua` and the Settings app,
  automatically, after a rebind or a new setting, with no edit to Guide.
- The catalog test passes, and fails when a referenced key, place or file is renamed.
- Every feature card's Try it and Settings buttons land in the right place.
- A question like "how do I make windows not bounce" finds Reduce motion through search, and the
  AI answers with a link to it.
- It opens in under 300 ms warm and works with no shell running.

## Questions, and what was decided

Built with these (2026-12-24): the name is Guide; Dial-E's tour stays (so Guide opens at login only
when Settings → Guide says so, once); still screenshots; Puffy's features are listed, its files
aren't touched; not published as its own repo. Say if you'd rather have another.

1. Name: "Guide", "Atlas", "Field guide" or another?
2. Should Guide replace Dial-E's onboarding tour, or should the tour stay and link to Guide?
3. Pictures: still screenshots, or short looped clips (bigger, but they show gestures)?
4. Should Puffy's features be in it now, though Puffy is parked?
5. Publish it as its own repo like the other apps, or keep it here only?

## Pitfalls already known in this repo

- A `Qt.resolvedUrl("../…")` that leaves the app's folder becomes `qrc:/qs-blackhole`. Link the
  shared files in, never reach up.
- New QML files go in their folder's `qmldir`. Colours are always `Roles.xxx`. Motion goes
  through the shared curves. A comment sits directly above what it explains (`quickshell/CLAUDE.md`).
- Dial-E's folder (`quickshell/`): its UI is the user's to build. Step 11's Dial-E entry point is
  explained to the user, not edited, unless they say "do it for me".
- `omniformis` must be the checkout's version (the release from August lacks `hypr binds --json`).
- Run `graphify update .` after code changes, and `scripts/parts/comment_spacing.py --check`.
