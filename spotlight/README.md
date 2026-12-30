# Spotlight

The search bar shell, from Jot's design "M3E Spotlight Shell": one bar in three connected pieces, 2 px
apart, that holds everything.

    what you type, or the control  |  the thing itself  |  its kind

**Nothing is cut to fit: each piece takes its size and shape from what it holds**, and the others make room. A
wallpaper is shown whole in its own ratio, every one with about the same share of the screen; a list is as high as
its rows and a row as high as its words; a name or a state widens its piece; what you type widens the field, and a
long password the lock. Only what no screen could hold is shortened: a list scrolls past 640 px, and a very long
message ends after six lines.

**And it says things with a symbol and a word**, not words alone: each kind and how a thing stands (✓ On, ▶ Playing)
on the right piece, a switch's two sides (sun and moon), tiles for Power, Workspaces and Shells, the windows
themselves.

At rest there is nothing on screen but a small handle on the bar's edge: the top one, or the edge you pick. Open the
bar and its pieces come in over that edge one after another, turning as they come, and rest near it; close it and they
go back over it, the last one first. What grows, a list or a picture, grows away from the edge.

- **Just type.** The bar rolls to the best match, whatever kind of thing it is, and the rest of its name
  shows after your letters. Enter uses it. When nothing goes by that name the bar shakes, and Enter asks
  the AI instead.
- **Or scroll.** ↑ ↓, the wheel or a drag on the middle piece go through the things; Tab, Page Up / Down or
  the same on the right piece go through the kinds: App, Setting, Control, Wallpaper.
- **The field turns into the control** of what's there: a slider (← →, or drag it), its two sides (Space, or a
  click on the other), a list (→ or Enter steps in, ↑ ↓ and Enter pick, Space is the switch at its top, Delete is the row's second button, ← or Esc steps
  out; tiles go every way), the music (Space, ← →), the AI. Type on and it's the field again.
- **A click** on the middle piece uses the thing; on the volume it mutes.
- **Wallpapers** open the middle piece into the picture, whole, with its name on a strip below. Scrolling and typing
  only show one: Enter puts it up, with its colours (a click does too, and the bar stays, so you can look). Settings →
  Wallpapers as you scroll puts each up as you get to it.
- Esc, or a click beside it, closes it.

## What's in it

- **App**: your apps, the ones you use most this week first.
- **Setting**: Volume, Brightness, Wi-Fi (a password is typed in the network's own row), Bluetooth, Sound
  output, Microphone, Dark mode, Wallpaper fit (whole, or cropped to fill), All settings.
- **Control**: Now playing (the whole cover on a cookie that stretches with the song; a click on
  it makes it the wallpaper), Notifications, Do not disturb, Ask the AI, Windows, Workspaces,
  Clipboard, Screenshot, Game mode, Airplane mode, Battery saver, Automations, Screen time, Shells and Power.
  What the computer can't do isn't there.
- **Wallpaper**: the pictures in ~/Pictures/Wallpapers.

And beside the bar, made of the same three pieces:

- **Volume and brightness** (`Osd.qml`) at the bottom as they change: drag, scroll, or click the cookie to mute.
- **A notification** (`Toast.qml`) from the top edge: a picture it brought whole; a click opens it, a right-click or its last piece
  dismisses it, and it goes after 6 s. Do not disturb keeps them in, except an urgent one. The server is Dial-E's
  (`dial-e/Notifs.qml`): one server, whichever shell runs.
- **The lock** (`Lock.qml`): a small cookie per letter. Wrong, and they drop out; right, and the pieces leave.
- Dial-E's screenshot tool, Puffy's desktop widgets and the Infinite layout's zoom out, as every shell has them.

Its mascot, a caterpillar of three pieces, is on the About card (Shells → About, `shared/About.qml`).

It has no Liquid Glass and no window for the administrator's password (only Puffy has one).

## The shared keys

Super + D opens it at your apps, Super + C at the settings, Super + Ctrl + W at the wallpapers, Super + Shift + P
at Power, Super + A at the AI; the same key again closes it.

## Run it

    scripts/shell switch spotlight                     # for real (back: scripts/shell switch droplet)
    qs -p ~/Dotfiles/spotlight                         # beside your own, to work on it
    qs -p ~/Dotfiles/spotlight ipc call spotlight toggle
    qs -p ~/Dotfiles/spotlight ipc call spotlight go wifi     # straight to one, by its key in Items.qml

Settings app → Spotlight: the bar's edge, how far from it it rests, how far the pieces turn, the handle, and whether scrolling puts
a wallpaper up. Its Motion tab has every spring.

## Files

- `Bar.qml`: the bar, its keys and what it's showing. `Mode.qml` is one of the things the field can be,
  `Piece.qml` a piece that arrives and leaves, `Reel.qml` what rolls in one, `RollArea.qml` the mouse on that.
- `Items.qml`: everything the bar can go to and what each does. Add one there; the comment at its top says
  what an item can have. `search.js` finds the one you mean (`scripts/tests/spotlight-search.test.js`).
- `Bar.qml`'s `stage` works out how big each piece is, from what it holds (`fieldWants`, `middleWants`, `rightWants`).
- `Level.qml`, `Choice.qml`, `Knob.qml`, `Rows.qml` and `Tiles.qml` (both a `Picker.qml`), `MediaPanel.qml`, `AskPanel.qml` + `Asker.qml`: the slider, the switch, the one in a list's head,
  the lists and tiles, the music, the AI. `SmallButton.qml`: a round button in them.
- `Cookie.qml`: the turning shape; `ItemCell.qml`: an item in the middle piece, `Caption.qml` a wallpaper's
  name under it. `Hints.qml`: how it works, the first few times.
- `Handle.qml`, `Osd.qml`, `Toast.qml`, `Lock.qml`: beside the bar. `shell.qml` puts them together.
- `Settings.qml`: its own settings (~/.local/state/spotlight/settings.json, watched). `Colors.qml`: the
  desktop's scheme, read again when it changes, so a new wallpaper recolours the bar without closing it.
- `motion.js`: every spring and time, which Settings app → Spotlight → Motion shapes; `Ease.qml` makes curves
  of them for `Move.qml`.
- Links to `../shared` (its README says what each is), and `dial-e` and `puffy` to those shells' folders, for
  the parts every shell shares.
