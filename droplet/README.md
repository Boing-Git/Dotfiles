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
- You don't have to hold the button the whole way. Let go and the circle you held swings
  back to its place; press on it to pick it up again.
- Pick up an earlier circle of the chain, or drag a circle back onto the one before it,
  to go back. Right-click, Backspace or a click on the empty screen goes back one. Esc, a
  click on the seed, or pushing the seed back into the edge lets it all run back in.
- Where a circle can be searched (Apps, a Wi-Fi password), just type. Enter takes the
  first circle on offer.
- More circles than fit: a page at a time, and a Scroll slider along the fan. Drag it, use
  the wheel, or arrow past the last circle; the circles flow along the fan as it moves.
- Everything moves like liquid. Circles are drops that stretch as they fly, wobble when
  they land or are touched, and drift a little in place. A circle buds out of its parent
  on a neck that thins in the middle and pinches off, and a joined chain keeps a thread.
  The circle you hold reaches out to the circles it passes near.

## What's in it

- **Control center**
  - **Wi-Fi**: on/off and the networks around, connected one first. Each network can be
    connected, disconnected or forgotten (if saved). A secured network you haven't saved
    asks for its password: type it while that network is the last circle.
  - **Bluetooth**: on/off, scan, and your devices. A device can be connected, disconnected
    or unpaired; a new one found by the scan can be paired.
  - **Volume** (mute, and a level slider), **Sound out** (pick the output), **Microphone**
    (mute, pick the input), **Brightness** (a level slider, via `brightnessctl` or `ddcutil`).
- **Sliders** (`Slider.qml`): a curved band along the arc where the circles fan out. Press
  on the band and drag along it, or drag the circle you hold onto it: where it is, is the
  level, live as you move, kept when you let go. The wheel and the keys move it a step. Mute
  sits just past the band's quiet end.
- **Apps**: the first nine of your own order (the dial shell's launcher keeps it), then
  All apps in alphabet groups. Type to find one by name, description or keyword.
- **Media**: a bigger circle wearing the album art and showing what's playing. Inside:
  back/forward 10 s, previous, play/pause, next, shuffle, repeat, and bringing the player
  to the front.
- **Windows**: every open window, to go to, make full screen or close.
- **Workspaces** 1–8.
- **Tools**: Screenshot, Dial-E's screenshot tool (`dial-e` links to Dial-E's folder): the
  screen holds still, you move and resize a box, then copy, save, annotate in Satty or take
  the whole screen. In Droplet its toolbar is round drops, and Copy a bigger one; Droplet's
  own circles vanish before the picture is taken. The wallpapers: big rounded squares, six
  at a time; type part of a name to find one.
- **Settings**: opens the dotfiles' Settings app at Droplet's page (Super + , too, in every
  shell). Every setting is there: Droplet's switches and its edge, Hyprland's layout, the
  shortcuts, every shell's motion.
- **Power**: lock, suspend, log out, restart, shut down. Each asks once more.

Circles show a dot on their rim when they're on (connected, playing, in use), and a
second line under their name (the network, the level, the artist).

## Run it

    qs -p ~/Dotfiles/droplet                              # for real (or: scripts/shell switch droplet)
    CIRCLES_DEMO=1 qs -p ~/Dotfiles/droplet           # tasks only say what they'd do
    qs -p ~/Dotfiles/droplet ipc call circles toggle  # open / close from a keybind

It answers the shells' shared keys too (`center`, `apps`, `wallpaper`, `power` toggle and
`screenshot open`, through `scripts/shell ipc`: hypr/modules/dialBinds.lua).

## Files

- `shell.qml`: the window, the pull from the edge, holding and dragging, typing (settings
  at the top: sizes, how far to pull, how circles fan out, the staggers).
- `Tree.qml`: what the circles are and what each task does. Add a circle there; the
  comment at its top lists everything a circle can have.
- `Bubble.qml`: a circle (a drop: its springs, wobble, drift, cover, dot, label, and the
  liquid to its parent).
- `Goo.qml`: the liquid between two circles (a neck that thins and pinches off, or a thread).
- `Slider.qml`: the curved slider; `Settings.qml`: Droplet's settings
  (~/.local/state/droplet/settings.json, watched).
- `dial-e`: a link to Dial-E's folder, for its screenshot tool (quickshell/screenshot, with
  `drops: true`). It loads Dial-E's Prefs with it, so its look follows Dial-E's settings.
- `Colors.qml` is a link to the desktop's current colour scheme, so it follows the theme.
