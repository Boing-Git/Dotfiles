# Droplet

The Droplet shell (it was called the circle shell): its mascot is a water droplet.

A shell where everything is a circle, and you get things done by dragging one circle onto
the next.

At rest there is nothing on screen, and passing the mouse over the edge does nothing.
Press on the edge (the right one; the Settings app's Droplet page moves it to the left,
top or bottom) and pull: a drop is drawn out of the edge on a neck of liquid, and once you have
pulled it far enough it comes free. That is the seed, and the first circles bud out round
it. The drop is still in your hand: drag it onto a circle and the two join. The drop
swings back to its place, you now hold the circle you dragged it onto, and the circles
inside that one bud out. Go on, each circle onto the next, until you drag one onto a task
(the tinted circles): it runs and lights up, and everything stays out, to do it again or
do another.

    edge → seed → Control center → Wi-Fi → Cafe upstairs → (type the password) → Connect

- One rule for every task: it stays out, unless it takes you somewhere else (an app, a
  window, a workspace, the power menu, a screenshot, another shell, an automation). Then
  the chain lights up from the seed to the task and runs back in. Closing a window goes
  back to the list of windows.
- Or just click. A click on a circle on offer joins it as if you had dragged onto it, a
  press on a slider's band sets the level there (drag along the band to change it), and
  a click on the edge pops the drop out.
- Or the keys. The arrows and Tab go from circle to circle (a ring shows where), Enter
  takes that circle (the first, if the ring is on none), Left and Right move a slider the
  ring is on, Page Up / Down scroll a long list. The shells' keys open Droplet straight at
  their circle: Super + C Control center, Super + D Apps, Super + Ctrl + W the wallpapers,
  Super + Shift + P Power, Super + Shift + S a screenshot of an area.
- You don't have to hold the button the whole way. Let go after a drag and the circle you
  held swings back to its place. A click on a circle of the chain (the seed too) picks it up:
  it follows the mouse without the button, and the next click puts it down.
- Pick up an earlier circle of the chain, or drag the circle you hold back onto any circle before it (the seed too),
  to go back. Right-click, Backspace or a click on the empty screen goes back one. Esc, or
  pushing the seed back into the edge lets it all run back in.
- Every circle can be searched: just type. A search bar bends round the outside of the
  circles on offer and fills as you type (Apps, the wallpapers and a Wi-Fi password search
  their own way; everywhere else the circles on offer by name). Enter takes the first circle
  on offer.
- More circles than fit: a page at a time, and a Scroll seekbar along the fan (a thin line,
  wavy while the list flows). Drag it, use the wheel, or arrow past the last circle; the circles
  flow along the fan as it moves. A fan that would sit far out (more than 500 px: the seed's
  twelve circles on a left or right edge) takes two rows instead: its first half nearest, the
  rest a row further out, each between two of the first. One that fits nowhere ahead of it
  bends round to where there is room.
- The way to anything stays the same, so your hand learns it: your apps keep their places,
  saved Wi-Fi networks and paired Bluetooth devices are in order by name (the dot says which
  is connected), and the seed's circles fan out to a half circle, close to the edge.
- Everything moves like liquid. Circles are drops that stretch as they fly, wobble when
  they land or are touched, and drift a little in place. A circle buds out of its parent
  on a neck that thins in the middle and pinches off (the seed's, from the edge, while it's
  still thick), and a joined chain keeps a thread. A thread is liquid too: move a drop and
  its middle lags behind, so it bows after it, thinner, and swings back straight with a
  wobble. The circle you hold reaches out to the circles it passes near.
- Circles, or M3E shapes (Settings app → Droplet → Circle shape): each circle wears a soft
  shape of its own from M3E's library, the same one every time (a cover is cut to it, the music
  stretches it); pictures stay rounded squares.

## What's in it

- **Control center**
  - **Wi-Fi**: on/off and the networks around, connected one first. Each network can be
    connected, disconnected or forgotten (if saved). A secured network you haven't saved
    asks for its password: type it while that network is the last circle.
  - **Bluetooth**: on/off, scan, and your devices. A device can be connected, disconnected
    or unpaired; a new one found by the scan can be paired.
  - **Volume** (mute, and a level slider), **App volumes** (one for each app that plays), **Sound out**
    (pick the output), **Microphone** (mute, pick the input), **Battery** (a laptop's), **Brightness** (a level slider, via `brightnessctl` or `ddcutil`).
  - **Notifications**: each waiting one, newest first (open it, or dismiss it), Clear all, and
    Do not disturb. A new one comes out of the edge three quarters along it as a drop with the
    app's icon, hanging on its strand, with a card beside it (the app, the title, the text): a
    click opens it, its own buttons (Reply, Snooze) do theirs, a right-click dismisses it, and it goes back in after 6 s
    (`NotifyDrop.qml`). Do not disturb keeps them in, except an urgent one. The server is
    Dial-E's (`dial-e/Notifs.qml`): one server, whichever shell runs.
- **Sliders** (`Slider.qml`): M3E's large slider bent along the arc where the circles fan out
  (a 56 px track, the handle a bar with gaps either side, a stop dot, the symbol inset, and
  the level in a bubble over the handle while it's held). Press
  on the band and drag along it, or drag the circle you hold onto it: where it is, is the
  level, live as you move, kept when you let go. The wheel and the keys move it a step. Mute
  sits just past the band's quiet end.
- **Apps**: your nine, each in its own place (`places.js`, kept in
  ~/.local/state/droplet/apps.json): an app keeps its place while you use it at least once a
  week (screen time), and a place left free goes to the one you used most. Then All apps in
  alphabet groups. Type to find one by name, description or keyword (your nine first), or a sum (`=12*4`), the web
  (`/web words`) or a file (`./name`) (`shared/Finder.qml`).
- **Media**: a bigger circle wearing the album art and showing what's playing. While it
  plays, the cover turns and the drop stretches with the music, each way round by its own
  pitch: the highest at 12 o'clock, the bass at 6 (cava, `Music.qml`, `music.js`; cava only
  runs while Droplet is out and something plays). Inside: previous, play/pause, next, the
  timeline (a seekbar that moves on by itself and stays wavy while it plays, flat while
  paused; drag it to seek), shuffle, repeat, and bringing the player to the front.
- **Tray**: the apps with a tray icon, each with its menu.
- **Windows**: every open window, to go to, make full screen or close.
- **Workspaces**: 1–8, and See all: the overview (`shared/overview`, Super + Tab), every
  workspace at once with its windows.
- **Wallpapers**: big rounded squares, six at a time; type part of a name to find one.
- **Screenshot**: Dial-E's screenshot tool (`dial-e` links to Dial-E's folder): the screen
  holds still, you move and resize a box, or take the whole screen, then take it: it's
  copied, and its thumbnail waits in the corner: tap it to annotate in Satty, drag it into an
  app, or leave it 5 s and it's saved. (Settings → All shells → *Show peek* off: saved at once,
  no thumbnail.) Its buttons are Droplet's own drops (`ShotDrops.qml`), budding out of a seed
  on the box's edge, each with its key under it; Droplet's circles vanish before the picture.
- **Settings**: opens OmniFormis's Settings app at Droplet's page (Super + , too, in every
  shell). Every setting is there: Droplet's edge, shapes, colours and glass, what every shell
  shares (All shells), Hyprland's layout, the shortcuts, every shell's motion.
- **Shells**: the shells' mascots on a card (`shared/About.qml`), and switching between them, as in Dial-E.
- **Power**: lock, suspend, log out, restart, shut down. Each asks once more.

Circles show a dot on their rim when they're on (connected, playing, in use), and a
second line under their name (the network, the level, the artist).

## Outside the circles

- **OSDs** (`Osd.qml`): change the volume and a drop comes out of the middle of Droplet's edge,
  hanging from it on a strand of liquid, with the level as a slider round it (press on it and
  drag, or the wheel). Keep changing it with the keys and the drop goes back into the edge
  while the slider straightens and thins into a slim bar along it (the same slider), as iOS
  does; put the mouse on the bar and it bends back round the drop. When it goes it slides
  into the edge, straight and slim. A
  click on the volume's drop mutes. The brightness shows through `qs ipc call brightness up |
  down | set 40` (a DDC monitor can't say when it was changed); `volume` and `brightness`
  answer the same calls as Dial-E's.
- **The AI** (`Assistant.qml`, Super + A): pull a drop down out of the middle of the top edge. It
  stretches, pinches off and spreads into the bar you type in; what it did drips out of the bar
  as a card (docs/assistant.md).
- **The lock** (`Lock.qml`, Super + L): the time, and under it a drop per letter, joined like
  water. A wrong password makes them drip away; the right one runs them together and it opens.
- **Sounds**: a small one for what you do (open, join, a step along a slider, thrown away). How
  loud, or off: Settings app → All shells → Action sounds.
- **Liquid Glass** (Settings app → Droplet → Design): the drops, their necks, the sliders and the
  cards turn into one body of clear glass that bends what's on the screen behind them, with a lit
  rim. How clear, how blurred and how bent are yours to set. What you've joined stays the accent, and
  what's behind is kept dark (or light) enough to read on. The screen is copied once as something
  comes out, so a video under the glass stands still in it. The lock screen stays Material, and game
  mode turns the glass off.
- **Reduce motion** (All shells too): nothing bounces, wobbles or drifts, in any shell; circles
  settle straight into place.
- **Desktop widgets** (`shared/desktop/DesktopWidgets.qml`, through the `puffy` link):
  the clock, calendar, media player, system vitals and music visualizer, the same in every
  shell. Settings app → Widgets switches each on and styles it; drag one anywhere and it stays.

## Run it

    qs -p ~/Dotfiles/droplet                              # for real (or: scripts/shell switch droplet)
    CIRCLES_DEMO=1 qs -p ~/Dotfiles/droplet           # tasks only say what they'd do
    qs -p ~/Dotfiles/droplet ipc call circles toggle  # open / close from a keybind

It answers the shells' shared keys too (`center`, `apps`, `wallpaper`, `power` toggle and `screenshot open`, through `scripts/shell ipc`: hypr/modules/dialBinds.lua).

## Files

- `shell.qml`: the window, the pull from the edge, holding and dragging, typing (settings
  at the top: sizes, how far to pull, how circles fan out, the staggers).
- `Tree.qml`: what the circles are and what each task does. Add a circle there; the
  comment at its top lists everything a circle can have.
- `Bubble.qml`: a circle (a drop: its springs, wobble, drift, cover, dot, label, and the
  liquid to its parent).
- `Goo.qml`: the liquid between two circles (a neck that thins and pinches off, or a thread).
- `Glass.qml`: the Liquid Glass design (its shader: `../shared/shaders/dropglass.frag`); `GlassBox.qml`:
  the glass under a card.
- `Slider.qml`: the curved slider and seekbar; `SearchArc.qml`: the search bar bent round the
  circles.
- `Settings.qml`: Droplet's own settings (~/.local/state/droplet/settings.json, watched), with
  what every shell shares from `Shared.qml`; `motion.js`: every spring, which Settings app →
  Droplet → Motion shapes.
- `Osd.qml`: the volume and brightness OSDs; `NotifyDrop.qml`: an arriving notification;
  `Assistant.qml`: the AI; `Lock.qml`: the lock.
- `Music.qml`: the music the Media circle stretches with; `ShotDrops.qml`: the screenshot tool's
  buttons; `places.js`: your apps' places. Tests: `scripts/tests/droplet-*.test.js`.
- Links to `../shared` (its README says what each is): `Shared`, `Mascot`, `Sounds`, `SpringValue`,
  `SmoothText`, `SymbolIcon`, `FocusRing`, `GameMode`, `Cava` + `music.js`, `CanvasOverview`,
  `m3shapes.js`, `Tray`, `Sound`, `Finder`, `PolkitDialog`, `About`.
- `dial-e`: a link to Dial-E's folder, which the screenshot tool (`../shared/screenshot`, with
  `drops: true`) is drawn with. It loads Dial-E's Prefs with it, so its look follows Dial-E's settings.
- `puffy`: a link to Puffy's folder, whose theme and parts the desktop (`../shared/desktop`) is
  drawn with (Dial-E has the same link).
- `Colors.qml` (`../shared/Colors.qml`) reads the desktop's current colour scheme and follows it live: a new theme reloads nothing.
