# Free Hand, the screen AI

An AI that **sees** your screen (ask it "what do I do here?") and **uses** your apps for you (click,
type, press by name), with a cursor of its own and a STOP it can't get around. It has a repo of its
own, [Boing-Git/free-hand](https://github.com/Boing-Git/free-hand): a copy of
[ziyu's Free Hand](https://github.com/ziyu/free-hand) (a Mac app, MIT) with a Linux version that
screenpilot was merged into. How it works, its options and its limits are in
[its README](https://github.com/Boing-Git/free-hand/blob/main/linux/README.md).

`freehand` and `screenpilot` are the same command. The service, its settings
(`services.screenpilot`) and `~/.config/screenpilot/env` keep the old name, so nothing you set up
changes.

## Using it

Through the running shell's own AI prompt (Super + A): anything about the screen goes to it.

- **Exact commands** are done at once, with no model: `click Save`, `type "hello"`,
  `search for Adele`, `press enter`, `scroll down`.
- **Anything else** goes to its model, which sees the screen and the focused window's buttons and
  fields by name.

- **Text from an app into a file**: "copy my notes from WhatsApp to ~/Dotfiles/todo.txt". It reads
  what shows, scrolls for more, and shows you the text before it adds it to the end of the file. The
  original stays. For exact spelling start the app with `--force-renderer-accessibility` (apps
  built on Chromium or Electron); without it, it reads the picture, so check the text first.

It asks before the first thing it does in each run, and before anything that looks like deleting,
sending, paying, installing or signing in. It never reads or fills password fields.

## Its keys

| Key | What |
|---|---|
| **Super + Escape** | **STOP**: whatever has the focus, in every submap, and while locked |
| Ctrl + Shift + Escape | carry on after a stop (or click Resume, top-right). With keyd here, Ctrl is the Alt key |
| Super + Shift + A, Super + Shift + D | the shell's AI prompt |
| Super + Shift + R | read the selected text aloud |
| Super + Shift + W | show or hide the AI's own desktop (the sandbox) |

They are the Screen AI group of `hypr/modules/keybinds.lua`; the Settings app changes them.

## Its model

Settings → All shells → **Screen AI model**, or `freehand backend local|magnitude|claude`:

- **Ollama** (standard): `ollama pull qwen3-vl:8b`. Nothing leaves this computer.
- **Magnitude**, for a model bigger than the graphics card (`docs/assistant.md` says how to get
  it). It takes the first model there that can see images. Slower than one that fits the card.
- **Claude**: sends its screenshots to Anthropic; needs `ANTHROPIC_API_KEY` in
  `~/.config/screenpilot/env`.

## Changing it

Its code is in the other repo, under `linux/`. After a push there, `nix flake update free-hand` in
these dotfiles takes it in. Its overlay holds copies of `shared/AiGlow.qml`, `shared/Shared.qml` and
`shared/shaders/aiglow.frag.qsb`: a change to one of those is copied there too.
