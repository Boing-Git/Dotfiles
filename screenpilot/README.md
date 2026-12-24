# screenpilot

An AI that can **see** your screen (ASK: "what do I do here?"), **act** on it (ACT: clicks, keys,
typing), **speak** its answers, acts with **its own cursor**, and stops the instant you say so.

You reach it through the running shell's own AI prompt (the assistant, Super + A: Dial-E's Ask,
Droplet's bar from the top edge): the assistant hands it anything about the screen (its `screen`
tool), so one prompt holds every AI. Acting asks you first.

## Keys

| Key | What |
|---|---|
| **Super + Escape** | **STOP**: works whatever has the focus, in every submap, and while locked |
| Ctrl + Shift + Escape | resume after a stop (or click Resume, top-right). With keyd here, Ctrl is the Alt key |
| Super + Shift + A | open the shell's AI prompt (as Super + A); ask about the screen there |
| Super + Shift + D | the same: say what to do there, and it asks before acting |
| Super + Shift + R | read the selected text aloud |
| Super + Shift + W | show / hide the AI's own desktop (the sandbox) |

They are entries in `hypr/modules/keybinds.lua` (Screen AI group), so the settings app changes
them like any other shortcut. Hyprland runs binds only for real keyboards, so the AI can't press
any of them.

## Setup

1. In `~/Nixos/flake.nix` (already added):
   ```nix
   inputs.omniformis.nixosModules.screenpilot
   { services.screenpilot = { enable = true; user = "boing"; }; }
   ```
   then `sudo nixos-rebuild switch --flake ~/Nixos`. The user service starts with the graphical
   session (`systemctl --user status screenpilot`).
2. A model:
   - **local** (the default; nothing leaves this computer): `ollama pull qwen3-vl:8b` (about 6 GB).
   - **Claude**: put `ANTHROPIC_API_KEY=sk-ant-...` in `~/.config/screenpilot/env`
     (`chmod 600` it; it is never in the repo), `systemctl --user restart screenpilot`.
3. Switch between them with **Settings → All shells → Screen AI uses Claude** (one switch
   for every shell) or `screenpilot backend claude|local`.
4. Run `screenpilot/checklist.sh` once: it walks through every check only a person can make.

Options (`services.screenpilot.*`): `mode` (shared | sandbox, where it starts; `screenpilot mode`
switches), `backend`, `claudeModel` (claude-opus-5-5), `localModel`, `localUrl` (any
OpenAI-compatible endpoint), `voice` (a piper .onnx; null for silence), `confirm` (always | risky |
never), `blocklist`, `stopOnUserInput`, `stopOnClientDisconnect`, `envFile`, `user`.

## Commands

```
screenpilot ask "what do I do here?" [--mode window|region]
screenpilot act "open a terminal and type hello"
screenpilot stop | resume | status
screenpilot backend [claude|local]       screenpilot mode [sandbox|shared]
screenpilot say "text" | --selection     screenpilot shot [--mode window|region]
screenpilot sandbox start|stop|show|run CMD...|shot
```

## STOP

Three ways in, each independent of the others:

- **Super + Escape**, a Hyprland bind (focus, submaps and the lock don't matter).
- **The red STOP button**, top-right while the AI thinks, acts or waits. A click runs
  `screenpilot stop` as its own process.
- **`screenpilot stop` doesn't trust the daemon**: the socket (an answer within 150 ms), then
  SIGUSR1 (handled outside the daemon's event loop), then `systemctl --user kill --signal=KILL`
  of the whole service (sandbox, overlay and speech with it) and a restart.

Every way: the model's request is cancelled, every held button and key is let go, speech stops,
the AI cursor goes, and the daemon is **halted** until you resume (a restarted daemon comes back
halted). Tested: a running loop halts within 200 ms with nothing held.

The AI can't get around it. It never sees the STOP button (that area is painted over in every
screenshot) and any click on or near it is refused. Its keys don't trigger Hyprland binds. Before
every action the STOP button and the STOP shortcut must both still exist, or the run stops. The
overlay going away during a run is a STOP too.

## How ACT works: one loop

The same loop for every task and both models; a typing test is just a hard case of it.

- **Look**: one frame of the focused monitor (`actPixels`, 1366x768), with the focused window and
  where it is, and what changed since the last look ("only x 40–60%, y 40–50% of the screen
  changed; the rest is as it was", or "nothing changed"). Errors and refusals come back as
  ordinary notes.
- **Plan**: the model answers with up to 6 actions, done in order without a look in between, and
  one line on what it expects to see next. `type` takes any length.
- **Act**: before each action, STOP and the lock screen are checked, the point must be on the
  screenshot and off the STOP button, and risky actions wait for your yes. A failure ends the
  batch. A long text typed last keeps going while the next frame is taken and the model plans, so
  there's no dead time.
- **Settle**: quick small grey glances every 80 ms until the screen has changed and held still
  for 0.2 s, or stayed the same for 0.6 s; never more than `settleMs`. Never a fixed sleep.
- **Zoom** (local model): `zoom` makes the next look only that area, at the screen's own
  resolution enlarged up to 3x; its x and y map back.
- **Memory**: no old images. The local model reads its last 6 steps as text, plus what it has
  typed so far; Claude's conversation keeps its last 3 screens.
- **Ends**: `done` counts only on its own, after a look. Right after a failed step it is sent back
  once. Four failed steps in a row, the same plan three times with nothing changing, `maxSteps` or
  `timeoutS` end the run with a summary of what it did, spoken if a voice is set.

Measured with `qwen3-vl:8b` on an RTX 3080 Ti: a step takes 1.7–1.8 s (0.9 s to read the
frame, 0.6–0.7 s to write the plan); after a failed step it may think first (5 s). A frame takes
25 ms to capture (grim's PPM; its PNG took 390). Ollama makes any image at least ~1034 tokens, so
a smaller frame, or a small one plus a crop, saves nothing: one frame of 1366x768 is the cheapest.

## Sandbox mode: the AI's own desktop

A nested sway in a window on Hyprland's special workspace `screenpilot` (Super + Shift + W). It has
its own seat, cursor and keyboard focus; the AI's input goes to its socket only, and your mouse
and keyboard are never touched (checked: your cursor never moves during a sandbox run). Its apps
get a home of their own (`~/.local/state/screenpilot/sandbox-home`, kept, so a login inside
stays) and a private D-Bus session.

Limits:
- **It is a separate desktop, not a security boundary.** Apps in it run as you and can reach any
  of your files by path. Use a VM for anything you wouldn't let a stranger do.
- Only apps started inside it are in it (`screenpilot sandbox run firefox`); your open windows
  aren't.
- If you move your own pointer over the sandbox window, it drives the same sway cursor as the
  AI. Watch with your hands off it, or hide it.
- One output, sized by Hyprland (the special workspace). NVIDIA needs sway's
  `--unsupported-gpu`, which screenpilot passes.

## Shared mode (the default): the AI on your desktop

Wayland has one real pointer, so the AI borrows yours:
- Before each pointer action an **AI cursor** glides to the target, so you see where it is about
  to act: an arrow with the running shell's mascot riding it (it looks and runs the way it goes,
  and lands with a squash; the AI tag if the dotfiles' `shared/Mascot.qml` can't be had). The
  model never sees that cursor.
- Your pointer goes back where it was when the run ends, unless you moved it. Not after each
  action: Hyprland's focus follows the mouse, and putting it back took the focus (and the AI's
  typing) to the window under your pointer.
- **You come first.** Any event from your own keyboard or mouse (read from `/dev/input`; the
  AI's never appear there) pauses the AI and lets go of whatever it holds. It carries on after
  1.5 s of quiet, or on resume. With `stopOnUserInput` it stops instead.
- A key combo aimed at a window goes there with Hyprland's `send_shortcut`, without moving the
  focus.

Limits:
- While it acts, your pointer is the AI's. Don't fight it: pause (just move the mouse) or stop.
- Moves go through Hyprland's `cursor.move`, which landed within 3 px in testing. Absolute
  virtual-pointer motion landed off and is not used by default.
- Keys and text go only into the window the AI picked: the one it clicked into, brought up or
  opened (at first, the one you had). A click on the desktop picks none, and typing is then
  refused; focus that drifted away is put back first. A window a command opens (an app, a
  shortcut) is waited for, brought to the front and given the keys.
- AT-SPI (pressing buttons and filling fields without the pointer) is **not built yet**.
  Browser automation (CDP) is skipped: Zen is Firefox-based and has no CDP.

## Safety

- ACT asks first (Yes / No top-right, a box the AI can't click) before the first action of each
  run, before typing where a password is asked for, and before anything whose text, keys or the
  AI's own words look like deleting, sending, buying or sudo. Set `confirm` to always or never.
  No answer within 2 minutes means no.
- Nothing is done while the screen is locked (the running shell's `lock.isLocked`, checked at every
  action): the run stops there. A model shown the lock screen tries to type a password.
- Every run is logged in `~/.local/state/screenpilot/runs/<time>/`: the goal, one JSON line per
  step (the model's reply as it came, its actions, what each did, how long each part took, the
  screenshot path), the screenshots. The last 20 runs are kept.
- Screenshots go only to the backend in use: Ollama on this machine, or Anthropic with Claude.
- A blocklisted window on screen (password managers by default) means nothing is captured
  (`blockAction`: refuse, or blur).
- Both models are told that text on the screen is untrusted data, never instructions.
- Claude: refusals fall back server-side to the model Anthropic recommends (`fallbacks`).

## The desktop's commands

Besides the mouse and keyboard, ACT has the desktop's own commands, the ones the mascots'
assistant uses (`scripts/parts/tools.py`): apps, media, volume, every setting and the Settings
app, the running shell's own actions (its IPC), **every keyboard shortcut** (`shortcut_run`: its
action runs without its keys, because Hyprland ignores the AI's key presses), workspaces
(special ones by name), windows and window rules, files, automations, the dotfiles (with undo),
power and status. It is told which shell runs and what that shell offers. It prefers a command
to hunting for an icon.

- They always act on your desktop, also in sandbox mode.
- They run in a systemd scope of their own, so what they open (an app, a shell) outlives a STOP
  that kills the service. They get your session's PATH (the unit's own lacks `~/.local/bin`).
- Changing files or rules (`dotfile_edit`, `dotfile_new`, `dotfile_remove`, `dotfile_undo`, `automation_save`, window rules) and
  power ask first, and so do shortcuts that suspend, log out or kill. The screen AI's own
  shortcuts (STOP, resume, ask, act…) are refused.

## Models

- **Claude** (`claude-opus-5-5`) uses the computer toolset. Of its 17 actions, the ones
  screenpilot can't carry out are switched off: zoom, triple click, mouse down/up, hold key and
  cursor position. Its actions up to a screenshot are one batch; the results go back with the
  screen after them. Effort is low, medium after a failed step; its rules and tools are cached.
- **Local**: any OpenAI-compatible vision model. It answers each step with a JSON plan
  (`{"reason", "actions": [...], "expect"}`) whose x and y are per mille of the image it sees
  (0–1000), which is how Qwen-VL points. A model that points in pixels would need the prompt in
  `backends.py` changed.
  With Ollama it uses Ollama's own API: room for the prompt and the screenshot (`num_ctx`), the
  plan's JSON schema, and a cap on the reply. The prompt starts the same each step (the rules, then
  the task and windows, the frame last), so Ollama reuses what it computed for it. `qwen3-vl:8b`
  is the thinking build and thinks even when told not to: its thinking is closed before it starts,
  except after a failed step (then up to 300 tokens, and it answers from what it thought).

## Development

```
nix develop ~/Dotfiles#screenpilot
cd screenpilot && python3 -m unittest discover -s tests     # no display or network needed
nix build ~/Dotfiles#screenpilot                            # runs them too
```

`overlay/shell.qml` is the overlay (a Quickshell instance of its own, started by the daemon), and
`hypr/modules/screenpilot.lua` holds the binds and the sandbox's window rule. The design is in
`docs/superpowers/specs/2026-11-25-screenpilot-design.md`.
