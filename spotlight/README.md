# Spotlight

The search bar shell, from Jot's design "M3E Spotlight Shell": one bar in three connected pieces, 2 px
apart, that holds everything.

    what you type, or the control  |  the thing itself  |  its kind

At rest there is nothing on screen but a small handle at the bottom edge. Open the bar and its pieces come
up one after another, turning as they come; close it and they leave the other way round, the last one first.

- **Just type.** The bar rolls to the best match, whatever kind of thing it is, and the rest of its name
  shows after your letters. Enter uses it. When nothing goes by that name the bar shakes, and Enter asks
  the AI instead.
- **Or scroll.** ↑ ↓, the wheel or a drag on the middle piece go through the things; Tab, Page Up / Down or
  the same on the right piece go through the kinds: App, Setting, Control, Wallpaper.
- **The field turns into the control** of what's there: a slider (← →, or drag it), a switch (Space or a
  click), a list (→ or Enter steps in, ↑ ↓ and Enter pick, Space is the switch at its top, Delete is the row's second button, ← or Esc steps
  out), the music (Space, ← →), the AI. Type on and it's the field again.
- **A click** on the middle piece uses the thing; on the volume it mutes.
- **Wallpapers** open the middle piece into the picture, and going from one to the next puts it up at once; the
  colours follow when you stop. The bar stays, so you can look. Coming in from the controls changes nothing yet,
  and typing only finds one: Enter puts it up.
- Esc, or a click beside it, closes it.

## What's in it

- **App**: your apps, the ones you use most this week first.
- **Setting**: Volume, Brightness, Wi-Fi (a password is typed in the network's own row), Bluetooth, Sound
  output, Microphone, Dark mode, All settings.
- **Control**: Now playing (the cover is cut to the bar's cookie and stretches with the song; a click on
  it makes it the wallpaper), Notifications, Do not disturb, Ask the AI, Windows, Workspaces,
  Clipboard, Screenshot, Game mode, Airplane mode, Battery saver, Automations, Screen time, Shells and Power.
  What the computer can't do isn't there.
- **Wallpaper**: the pictures in ~/Pictures/Wallpapers.

And beside the bar, made of the same three pieces:

- **Volume and brightness** (`Osd.qml`) at the bottom as they change: drag, scroll, or click the cookie to mute.
- **A notification** (`Toast.qml`) from the top edge: a click opens it, a right-click or its last piece
  dismisses it, and it goes after 6 s. Do not disturb keeps them in, except an urgent one. The server is Dial-E's
  (`dial-e/Notifs.qml`): one server, whichever shell runs.
- **The lock** (`Lock.qml`): a small cookie per letter. Wrong, and they drop out; right, and the pieces leave.
- Dial-E's screenshot tool, Puffy's desktop widgets and the Infinite layout's zoom out, as every shell has them.

It has no mascot, no Liquid Glass and no window for the administrator's password (only Puffy has one).

## The shared keys

Super + D opens it at your apps, Super + C at the settings, Super + Ctrl + W at the wallpapers, Super + Shift + P
at Power, Super + A at the AI; the same key again closes it.

## Run it

    scripts/shell switch spotlight                     # for real (back: scripts/shell switch droplet)
    qs -p ~/Dotfiles/spotlight                         # beside your own, to work on it
    qs -p ~/Dotfiles/spotlight ipc call spotlight toggle
    qs -p ~/Dotfiles/spotlight ipc call spotlight go wifi     # straight to one, by its key in Items.qml

Settings app → Spotlight: where the bar rests, how far the pieces turn, the handle, and whether scrolling puts
a wallpaper up. Its Motion tab has every spring.

## Files

- `Bar.qml`: the bar, its keys and what it's showing. `Mode.qml` is one of the things the field can be,
  `Piece.qml` a piece that arrives and leaves, `Reel.qml` what rolls in one, `RollArea.qml` the mouse on that.
- `Items.qml`: everything the bar can go to and what each does. Add one there; the comment at its top says
  what an item can have. `search.js` finds the one you mean (`scripts/tests/spotlight-search.test.js`).
- `Level.qml`, `Knob.qml`, `Rows.qml`, `MediaPanel.qml`, `AskPanel.qml` + `Asker.qml`: the slider, the switch,
  the lists, the music, the AI. `SmallButton.qml`: a round button in them.
- `Cookie.qml`: the turning shape; `ItemCell.qml`: an item in the middle piece.
- `Handle.qml`, `Osd.qml`, `Toast.qml`, `Lock.qml`: beside the bar. `shell.qml` puts them together.
- `Settings.qml`: its own settings (~/.local/state/spotlight/settings.json, watched). `Colors.qml`: the
  desktop's scheme, read again when it changes, so a new wallpaper recolours the bar without closing it.
- `motion.js`: every spring and time, which Settings app → Spotlight → Motion shapes; `Ease.qml` makes curves
  of them for `Move.qml`.
- Links to `../shared` (its README says what each is), and `dial-e` and `puffy` to those shells' folders, for
  the parts every shell shares.
