# Puffy: watch the video, fix everything

Asked (2026-12-25): "continue on the puffy, analyse the video and fix puffy, everything in one go",
and write down what is checked before doing anything, so nothing is forgotten.

This file is the record. Every step is written here before it's done, and ticked after it was
checked. `[ ]` to do, `[x]` done and checked, `[-]` looked at and left, with the reason.

## Steps

- [x] 1. Watch all of `docs/media/2026-11-28 13-06-36.mp4` (8:00) and list what's wrong, with its time
- [x] 2. Hear whether anyone speaks in it: no, the sound track is silent
- [x] 3. Compare each item with Puffy as it is now (some were fixed on 2026-12-03)
- [x] 4. The open Puffy items in `todo.txt`
- [x] 5. `puffy/references`: the notes and the four pictures against the launcher, colour schemes and player
- [x] 6. Look at every Puffy panel in the test desktop, top, bottom, left and right pill
- [x] 7. What other shells got while Puffy was left out: sounds, landing burst, AI glow, Guide
- [x] 8. Fix it all
- [x] 9. Every test, every shell and app loads, look again at what changed
- [x] 10. `todo.txt`, docs and Guide's cards say what's true now

## What the video shows

It was recorded on 2026-11-28, so some of this is fixed already: step 3 says which.

- [x] V1  0:18 the control center's reload button (asked to go)
- [x] V2  0:18 the control center cuts its media card in half; you have to scroll to it
- [x] V3  0:39 with nothing playing, the lyrics arrow opens a tall empty box ("[Unsynced Lyrics]")
- [x] V4  0:51 the shortcuts sheet shows variable names (SMM, SQM, STM), not Super, Ctrl, Shift
- [x] V5  1:03 colour schemes: names are black on dark cards, so they can't be read
- [x] V6  1:03 colour schemes: three cards in a panel that is mostly empty
- [x] V7  1:15 Wi-Fi off empties the panel down to a bare title, with no word on why
- [x] V8  1:24 going back from Bluetooth, both pages show through each other
- [x] V9  1:36 the workspace strip and the clock draw over each other in the pill
- [x] V10 1:39 the music note is gone from both media cards once a window has covered them (again at 3:03)
- [x] V11 1:39 brightness shows some 5% after a restart, whatever the screen is at (again at 2:27, 7:24)
- [x] V12 1:46 the game library lists Proton and its runtimes as games
- [x] V13 1:48, 1:57 the wallpaper picker loads from nothing every time it opens, for seconds
- [x] V14 2:12 edit mode: the remove badges in the first column are cut off on the left
- [x] V15 2:30 Display Scale's rows are near black, unlike every other list
- [x] V16 2:57, 3:09 Quickshell crashes when light or dark is switched
- [x] V17 3:00 on, the shell's own settings window (moved into the Settings app since)
- [x] V18 4:15 the Wi-Fi list's "Scanning…" row jumps and its indicator is cut off
- [x] V19 7:18 the media widget lost its card: words straight on the wallpaper
- [x] V20 7:27 the lock screen: a flat colour with an empty bar

## Findings

Written before any fix (2026-12-25). "Now" is Puffy as it stands today, read in the code and
looked at in a test desktop with the pill on the right.

### The video's items, now

| | Now | To do |
|---|---|---|
| V1 | the settings window's button is gone; the control center's header still has one | remove it (`dotfiles` and Settings both reload) |
| V2 | fixed: the panel grows with what's in it, up to 800 | |
| V3 | still there: `MediaPlayer.qml` opens 650 tall with no player, and says "[ Unsynced lyrics ]" over nothing | no arrow without a song, closes when the player goes |
| V4 | fixed: it shows the keys themselves | says "No shortcuts found" when the list couldn't be read: say that instead |
| V5, V6 | fixed: redesigned as a carousel with readable names | |
| V7 | fixed: says Wi-Fi is off | |
| V8 | redesigned | check by eye |
| V9 | cause found: `HyprWorkspaces` fades out over the clock, which comes back in one frame | the clock waits until the strip is gone |
| V10 | the cover is drawn another way since | check by eye with a window over it |
| V11 | cause found: read once with `ddcutil`, and some monitors always answer 0 (Dial-E's `BrightnessLevel.qml` says so). Laptops' backlights aren't read at all | a 0 is not believed, the last set level is kept, `brightnessctl` first |
| V12 | still there: `scripts/parts/steam.py` only skips one id | skip Proton, runtimes, redistributables |
| V13 | cause found: the whole page is thrown away at each close | keep it once opened, look for new pictures at each opening |
| V14, V15 | redesigned | check by eye |
| V16 | the theme is re-read in place now, nothing restarts | switch it many times in the test desktop |
| V17 | done: Settings app | |
| V18 | redesigned: the header shows it's busy | |
| V19, V20 | redesigned | check by eye |

### Seen besides the video

- [x] F1 wallpapers: the header's band runs past the search bar, with an uneven left edge
- [x] F2 `/ask`: the mascot sits on the clear button's neighbour, and there is no AI glow
- [-] F3 launcher, right pill: a selected app's card shows a second, faint icon and a big blank side
- [x] F4 overview: a small dark square over the pill (maybe only in the test desktop)
- [x] F5 an empty game library is a small blank panel with a Steam button, and no word
- [x] F6 the header's "Control Center · 16": the up time lost its unit
- [x] F7 debug lines in the log (`[DEBUG]`, `[SHELL]`, `[GAMELIBRARY]`, `[Lens Debug]`…)
- [x] F8 `/home/boing` written into eight places, so it only works for one user name
- [x] F9 vim keys in Puffy's grids are H J K L and A S D F by letter, not the keys set in
      `hypr/modules/variables.lua` (VimLeftKey…), so they're wrong on Colemak-DH
- [x] F10 opening the colour schemes closes fewer panels than every other panel does
- [x] F11 desktop widgets start on top of each other (clock and visualizer)

### Open in `todo.txt`

- [x] T1 the launcher says "Settings → Extras"; the page is Settings → All shells
- [x] T2 the Wi-Fi tile switches and looks on with no Wi-Fi adapter
- [x] T3 arrow keys between the overview's windows
- [x] T4 keys in the panels outside `keynav.js` (Wi-Fi, Bluetooth menus)
- [-] T5 flipped cards in the launcher and media island are a little see-through

### Got by the other shells, not by Puffy

- [x] N1 sounds (`shared/Sounds.qml`)
- [x] N2 the landing burst
- [x] N3 the AI glow (`shared/AiGlow.qml`)
- [x] N4 a way into Guide

## What was done (2026-12-25)

Looked at in the hidden test desktop (sway, no real Hyprland) with the pill at every edge, dark and
light. The rest of the shell's look was left as it was.

- V9 the clock waits for the strip's fade. Read in the code only: the strip needs real Hyprland
- V11 `daemons/Brightness.qml` is the one owner: `brightnessctl`, else `ddcutil`; a 0 isn't believed and
  the last level set is kept. The pop-up's slider sets the screen now. No real screen to try it on
- V12 `scripts/parts/steam.py` skips Steam's own tools (`scripts/tests/steam.test.py`), and the library
  looks again each time it opens
- V13 the page is kept once opened. Its grid lost its add and move animations: one cut short left a
  picture missing or in another's place
- V16 five switches in a row, nothing stopped and no wrong colours
- F2, N3 the light round the search in `/ask`, its dots under the words
- F3, T5 left: the faint icon is the back of the card, asked for in task 29 (`Vars.backOpacity`)
- F4 only in the test desktop (a screen with no size); a size of 0 is guarded against now
- F9 `theme/VimKeys.qml`: the keys' places, not their letters, as docs/keyboard.md has it
- T3 Tab and Shift+Tab step through the windows, Enter goes to the picked one, the arrows stay with
  the workspaces. Not tried with windows: needs real Hyprland
- T4 Tab, arrows, Enter and Escape already work in the pages

Found on the way, and fixed: the lock screen read names that weren't there, so it had lost its
font, its easing and its mascot switch; Escape took two presses in the wallpapers; the "Clear all"
bar lay over the sliders while arranging tiles; "No new notifications" was cut off at the bottom.
