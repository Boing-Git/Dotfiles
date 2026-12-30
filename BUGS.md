# Bugs in the video

From the screen recording of 2026-12-30, 00:35 (31 minutes, no speech). The times are minutes:seconds in the video.
Repeated sightings are one line. **(?)** = seen, but it may be on purpose or have another cause.
Ticked: seen working on the real desktop. *Fixed, not seen yet*: fixed in the code or in a hidden test session, still to be looked at on the real one.
The open ones say why.

## Broken: fix first

- [ ] Quickshell crashes when you switch from Droplet to Puffy, and a crash window opens `16:22` · *fixed, not seen yet*
- [ ] Applying a preset also ends in "Quickshell has crashed" `14:20` · *fixed, not seen yet*
- [x] After moving a widget in edit mode and pressing Done, there are two of it. Seen with the calendar `21:53`, media player `22:13`, apps folder `23:09` and to-do list `25:08`
- [ ] The doubled media players each expand on their own and cover each other `23:10` · *fixed, not seen yet*
- [ ] Changing the theme, colours, wallpaper or preset restarts every widget: 0%, empty cards, the weather loads again `1:11` `1:28` `2:46` `14:21` `15:11` · *fixed, not seen yet*
- [ ] Picking a preset or a wallpaper in edit mode throws you out of edit mode `2:45` `18:08` · *fixed, not seen yet*
- [ ] Settings jumps to the Droplet page by itself when the colours or a preset change `14:20` `15:42` `15:51` `18:01` · *fixed, not seen yet*
- [ ] Scrolling a Settings page changes the sliders that pass under the pointer `19:47` `23:22` `23:53` · *fixed, not seen yet*
- [ ] A slider lets go in the middle of a drag, on the Terminal page and in Hyprland `7:43` `12:18` · *fixed, not seen yet*
- [x] Brightness reads 7% again after you set it to 100% (Droplet `3:25`), and drops from full to almost empty after a wallpaper change (Puffy `18:00`)
- [ ] The media player shows a grey note instead of the album cover, often until the shell restarts `6:38` `8:21` `10:35` `13:05` `14:06` · *fixed, not seen yet*
- [ ] In the horizontal media player, the cover hides the artist, time, shuffle button and part of the title `22:57` `25:19` `28:36` · *fixed, not seen yet*
- [ ] On Dial-E's selected item, the round badge covers its icon and name `25:43` `28:40` `29:12`  
  *Open: Dial-E's look: yours to change. `badgeInset: 4` in `quickshell/controlcenter/ControlCenterSettings.qml`, try -8*
- [ ] The weather widget stays on "Can't reach the weather" and doesn't try again by itself `0:01` `0:30` · *fixed, not seen yet*
- [ ] Droplet's Frost slider changes nothing you can see on the circles `6:03` `6:07` `6:12` · *fixed, not seen yet*
- [ ] The two cursor size sliders don't change the pointer `12:15` · *fixed, not seen yet*
- [ ] Window style "Solid" leaves the terminal see-through `11:02` · *fixed, not seen yet*
- [ ] Changing the layout doesn't rearrange the windows that are already open: Infinite to Scrolling `12:53`, and back `13:15` · *fixed, not seen yet*
- [ ] "Go to" says it went to the Spotify window, but no window appears `3:53` · *fixed, not seen yet*
- [ ] Droplet says a Bluetooth device is disconnected while it still shows as connected; the device then connects again `1:50` · *fixed, not seen yet*
- [ ] The visualizer's Output "raw" fills the terminal with garbage `9:17` · *fixed, not seen yet*
- [ ] The visualizer's Output "sdl" is offered, but this cava can't use it and quits `9:19` · *fixed, not seen yet*
- [ ] The visualizer's "Grows from: Middle" makes cava quit when the output is ncurses `9:47` · *fixed, not seen yet*
- [ ] After one of those, setting a good value again doesn't bring the visualizer back `9:21` `9:49` · *fixed, not seen yet*
- [ ] The "Theme" colour scheme doesn't reach the Settings app, and turns window borders plain white `15:11` · *fixed, not seen yet*

## Droplet

- [ ] Circles cover the names of their neighbours, in the menu, Bluetooth and the Windows list `1:45` `2:52` `3:47` `4:11` `4:31`  
  *Open: still happens here in the Windows list: long window names lie over the next circle*
- [ ] Pieces of Droplet flash in the top-left corner on every reload `1:11` `2:46` `14:21` `15:11` · *fixed, not seen yet*
- [ ] The screen freezes for a moment when Droplet opens `4:23` `6:02`  
  *Open: measured in a test session: 0.1 s each time, making the circles. The long freeze (reading the monitor's brightness) is gone from the code; to be timed on the real desktop*
- [ ] Bluetooth circles change places under the pointer while it scans `3:06` · *fixed, not seen yet*
- [ ] Connect turns into Disconnect just as you reach for it `1:49` **(?)** · *fixed, not seen yet*
- [ ] New Bluetooth devices show only a hardware address `3:07` **(?)** · *fixed, not seen yet*
- [ ] The Bluetooth circle says only "On" while a device is connected `1:53` · *fixed, not seen yet*
- [ ] The big album cover pops up over the open menu `4:01` · *fixed, not seen yet*
- [ ] The song's circle loses its cover and shows a plain note `1:44` `4:06` `5:42` · *fixed, not seen yet*
- [ ] Volume appears as a bare slider with no icon or number, over Spotify `1:35` · *fixed, not seen yet*
- [ ] App volumes says 3 apps but lists 2 `3:12` `30:32` · *fixed, not seen yet*
- [ ] An app's volume shows two different numbers while you drag `3:17` · *fixed, not seen yet*
- [ ] The text in the top pill sticks out while the pill catches up `2:58` `30:40` · *fixed, not seen yet*
- [ ] Pulled out off-centre on the top edge, the circles are jumbled instead of an arc `5:47` · *fixed, not seen yet*
- [ ] The Tray circle is missing after a shell restart or Game mode `2:52` `3:35` · *fixed, not seen yet*
- [ ] The Automations count says 0, then 1 `2:52` `3:28` · *fixed, not seen yet*
- [ ] Workspaces lists 8, but the overview shows 10 `4:13` **(?)** · *fixed, not seen yet*
- [ ] Most tray menu entries have the same empty ring as icon `4:33` `30:44` · *fixed, not seen yet*
- [ ] "About" opens the shell switcher `5:07` **(?)** · *fixed, not seen yet*
- [ ] With "Circles" chosen, the song's circle is still lumpy `5:58` **(?)**  
  *Open: on purpose: it stretches with the music (Settings → All shells)*
- [ ] The connecting line runs through the Bluetooth label `1:51` · *fixed, not seen yet*
- [ ] After Next, the timeline shows a wrong time for a moment `4:06` · *fixed, not seen yet*
- [ ] The AI bar drops over the Settings header and its search field `5:33`  
  *Open: on purpose: it is a bar over whatever is open*
- [ ] The music panel pops out over windows and the to-do list on each song change `20:14` `23:52` **(?)**  
  *Open: on purpose: it says which song started*
- [ ] The lock screen mascot flies in from the top-left corner `5:19` **(?)** · *fixed, not seen yet*

## Puffy

- [ ] The launcher is turned on its side `17:40` **(?)**  
  *Open: on purpose: it turns with a pill on the left or right*
- [ ] Volume and brightness pop up by themselves at start and after a wallpaper change `16:21` `18:09` · *fixed, not seen yet*
- [ ] The song's name, time and buttons can't be read on a light album cover `16:49` `18:00` · *fixed, not seen yet*
- [ ] The clock pill covers the left of the to-do list; Droplet's side pill does the same `16:25` `18:13` `20:00` `24:00`  
  *Open: still happens here in Puffy: the pill lies over the left of the to-do list*
- [ ] The control center opens with its tiles in a pile, then they jump into place `17:38` `18:14` · *fixed, not seen yet*
- [x] A stray scribble stays in the top-right corner, in every shell afterwards `16:24` `20:12` `24:00` `29:12`  
- [ ] Tray menus are too narrow and cut their entries off; tiles show through them `16:49` · *fixed, not seen yet*
- [ ] The brightness icon is cut off when the slider is low `16:45` `18:15` `25:35` · *fixed, not seen yet*
- [x] Highlights stay on a tile after the pointer has left `16:57`  
- [ ] The old and new page are drawn over each other when Bluetooth or Wi-Fi opens `16:58` · *fixed, not seen yet*
- [ ] The music player is cut off at the bottom while you edit tiles `17:20` · *fixed, not seen yet*
- [ ] The chips under "Add tiles" overlap for a moment `17:25` · *fixed, not seen yet*
- [ ] The control center follows light and dark later than the rest `17:10` · *fixed, not seen yet*
- [ ] The small player's progress ring runs into the pause button, and its title overlay misses the cover's shape `16:26` · *fixed, not seen yet*
- [ ] The top icon in the clock pill is only a sliver `16:25` **(?)** · *fixed, not seen yet*
- [ ] Some launcher icons have a black square behind them `17:42` **(?)**  
  *Open: it is in those apps' own icon files, most likely*
- [ ] One toggle sits alone on its own row `18:00` `25:35` **(?)**  
  *Open: the row has room for two: add or remove a tile*

## Dial-E

- [ ] The dial flashes small and brown when it changes to Automations, and its middle jumps through three texts `26:08`  
  *Open: the text no longer jumps; the brown flash is Dial-E's look (`ReaderCard`'s `fill`)*
- [ ] An automation's steps run together, with raw steam:// addresses `26:09` · *fixed, not seen yet*
- [ ] On glass, white icons and text disappear over a bright wallpaper `26:13`  
  *Open: Dial-E's look: a darker tint behind them (Settings → Dial-E → Liquid glass)*
- [ ] Few items are repeated all the way round: apps `25:45`, automations `26:09`, "All clear" `29:48` **(?)**  
  *Open: on purpose: the ring has no gap*
- [ ] The volume flashes as muted while you turn the ring `25:48` **(?)** · *fixed, not seen yet*
- [ ] A Dial-E preset also changes the look of all desktop widgets `26:02` · *fixed, not seen yet*
- [ ] Brightness differs between Puffy and Dial-E `25:35` · *fixed, not seen yet*

## Desktop widgets

- [ ] The calendar cuts off today's date: "Wednesday ..." `0:01` `2:02` `21:49` · *fixed, not seen yet*
- [ ] A newly shown calendar or weather widget lands on top of others `21:46` `24:48` · *fixed, not seen yet*
- [ ] The weather error offers "Change the town" when the town isn't the problem `0:10` · *fixed, not seen yet*
- [ ] The clock face in the timer, stopwatch and alarm popup is almost invisible `0:17` · *fixed, not seen yet*
- [ ] Nothing on the desktop shows that a timer or alarm is running `0:46` **(?)** · *fixed, not seen yet*
- [ ] A ringing alarm draws the clock and alarm card over open windows `5:02` **(?)**  
  *Open: on purpose: an alarm you can't see is no alarm*
- [ ] The timer's stop button jumps left while "Time's up" closes `9:29` · *fixed, not seen yet*
- [ ] Two rows are lit at once in the right-click menu `0:59` `2:09` · *fixed, not seen yet*
- [ ] The visualizer's right-click menu cuts off its first item `13:52` · *fixed, not seen yet*
- [ ] The wallpaper pictures in the right-click menu load late `2:09` `14:07` `22:02` · *fixed, not seen yet*
- [ ] Widgets take seconds to come back after Game mode, and vanish once more on the way `3:37` · *fixed, not seen yet*
- [ ] The expanded media player covers the RAM, GPU and Disk cards `22:01` · *fixed, not seen yet*
- [ ] The lyrics panel loads for seconds, then is empty with no message `22:03` · *fixed, not seen yet*
- [ ] The media player's clock jumps two seconds at a time `22:30` · *fixed, not seen yet*
- [ ] Changing the cover's shape flashes it at full size first `22:31` · *fixed, not seen yet*
- [ ] At the start of a song, the progress wave is a loose blob `2:02` `20:46` · *fixed, not seen yet*
- [ ] The blurred cover behind the media player shows its hard edges `1:40` `2:03` · *fixed, not seen yet*
- [ ] The Bluetooth battery widget shrinks and leaves a hole `1:40` · *fixed, not seen yet*
- [ ] The water widget's empty parts disappear on the album cover wallpaper `1:42` · *fixed, not seen yet*
- [ ] RAM counts in GiB but says GB, unlike Disk beside it `8:04` `10:31` `13:04` · *fixed, not seen yet*
- [ ] The clock's hour marks run through the date and seconds dot `21:17` · *fixed, not seen yet*
- [ ] The visualizer grows over the CPU card when you add bars `24:31` · *fixed, not seen yet*
- [ ] Lines mode ignores the two-colour gradient `24:06` **(?)** · *fixed, not seen yet*
- [ ] Widgets follow a setting about half a second late `21:14` `22:56` · *fixed, not seen yet*

## Edit mode

- [ ] Resize handles cover the widget, or float away from it `2:12` `2:16` `14:09` `24:53` · *fixed, not seen yet*
- [ ] The resize handle drifts from the pointer while you drag `14:09` · *fixed, not seen yet*
- [ ] Widgets can be made too small to read, or cover their neighbours `2:15` **(?)**  
  *Open: the smallest size is now 70 %; covering a neighbour by hand is still allowed*
- [ ] Widgets flash over open windows when edit mode opens or closes `18:01` `21:48` `22:03` · *fixed, not seen yet*
- [x] Overlapping widgets are stacked in another order than on the desktop `21:48`  
- [ ] Headings in the Style panel are sliced off when you scroll `2:42` · *fixed, not seen yet*
- [ ] Changing the shell style also changes the widget style `2:36` **(?)**  
  *Open: on purpose: pick the widget style after it; a Dial-E preset no longer does this*
- [ ] The wallpaper picker opens with nearly all pictures empty `18:02` · *fixed, not seen yet*

## Wallpaper and theme

- [ ] The wallpaper doesn't fill the screen, and its dots stop at a hard edge `3:32` `6:10` `13:05` `20:00` `26:00`. The newer "Wallpaper fit: crop" setting may already solve this  
  *Open: not changed: Settings → Theme → Wallpaper fit → crop fills it*
- [ ] The big album cover flies over open windows, then snaps behind them `5:37` `6:09` `14:27` `18:49` · *fixed, not seen yet*
- [ ] Another wallpaper flashes by when a preset or colour is applied `2:46` `15:11` · *fixed, not seen yet*
- [ ] A preset arrives in pieces: widgets, then colours, then wallpaper `2:43` `14:18` · *fixed, not seen yet*
- [ ] A preset doesn't bring its wallpaper while the album cover is the wallpaper `2:44` · *fixed, not seen yet*
- [ ] The album cover wallpaper goes away by itself, after Game mode `3:31`, at the top edge `6:09` and after changing the effect `15:56` · *fixed, not seen yet*
- [ ] The wallpaper wipe stutters, and new colours arrive before the picture `1:28` `18:09` · *fixed, not seen yet*
- [ ] Puffy's light mode doesn't reach Settings and the widgets `17:11` · *fixed, not seen yet*
- [ ] A white line runs along the top of the album cover `1:41` · *fixed, not seen yet*
- [ ] A raw "Config reloaded" box appears after a wallpaper change `18:10` · *fixed, not seen yet*
- [ ] The terminal's tab bar doesn't follow the theme `8:10` · *fixed, not seen yet*
- [ ] Selected text in OBS can't be read `0:00` `4:23` · *fixed, not seen yet*

## Windows, terminal, screenshots

- [ ] New terminals are too small for their welcome text, so it wraps into a mess `7:41` `8:00` `10:22` `13:16` `18:46` · *fixed, not seen yet*
- [ ] A blurred box flashes before a new window appears `7:39` `8:25` `10:21` `17:31`  
  *Open: the blur is there at once while the window is still fading in. A shorter "Fade in" (0.5 s → 0.17 s) cures it, but that is your own Custom motion: your choice. `blur.proportional` also cures it, but hides the widgets*
- [ ] A new window opens behind the floating ones `12:57`  
  *Open: Hyprland keeps floating windows over tiled ones*
- [ ] In Scrolling, the view can slide past the last window to an empty desktop `13:04` **(?)**  
  *Open: Hyprland's own layout*
- [ ] "Application Not Responding" flashes up for the terminal `13:15` · *fixed, not seen yet*
- [ ] "Music visualizer settings" opens in a Settings window that is mostly off-screen `13:53` · *fixed, not seen yet*
- [ ] Settings turns solid when it loses focus, the terminal doesn't `8:02` `10:23` · *fixed, not seen yet*
- [ ] The screenshot tool freezes the pointer into the picture `4:38` `20:05`  
  *Open: still happens here: Hyprland hides the pointer only every half second while the mouse is still, and waiting that long inside the tool wasn't enough*
- [ ] The tooltip on the screenshot toolbar's close button is an empty bar `20:06` · *fixed, not seen yet*
- [ ] A dragged screenshot thumbnail jumps away from the pointer `4:43` · *fixed, not seen yet*
- [ ] The Guide offers to switch to Puffy while Puffy is running `17:31` · *fixed, not seen yet*
- [ ] The file ring keeps the last option selected when the pointer is back in the middle `19:12` · *fixed, not seen yet*

## Settings app: how it behaves

- [ ] It opens frozen for about a second, with the wrong page lit and unreadable buttons `26:00` `30:08` · *fixed, not seen yet*
- [ ] The page scrolls to an older control by itself, after edit mode `21:48` `22:03` `24:50` or when the pointer returns `12:22` · *fixed, not seen yet*
- [ ] Wi-Fi says "Looking for networks..." all the time `6:24` · *fixed, not seen yet*
- [ ] One click on the connected Wi-Fi network drops it, and the list reshuffles under the pointer `6:28` · *fixed, not seen yet*
- [ ] Joining a saved Wi-Fi network stays on "Connecting..." `6:30` **(?)** · *fixed, not seen yet*
- [ ] Bluetooth says "No Bluetooth adapter" for a moment `6:37` · *fixed, not seen yet*
- [ ] Task manager: choosing GPU empties the list for a second, then it isn't sorted by GPU, and one name is nonsense `7:00` · *fixed, not seen yet*
- [ ] Task manager: Memory keeps the old order for about a second `6:56` · *fixed, not seen yet*
- [ ] Computer says /boot has 0 GB free while its bar is a third full `7:09` · *fixed, not seen yet*
- [ ] The disk's size differs between Settings and the widget `7:09` · *fixed, not seen yet*
- [ ] Long dropdown lists hide entries with no sign of it; QWERTY (US) is one `12:05` · *fixed, not seen yet*
- [ ] Dropdown lists have no visible edge `5:49` `12:05` `20:50` `22:28` · *fixed, not seen yet*
- [ ] The outline round a dropdown button sticks out or is cut off `5:51` `12:59` `20:51` `24:03` · *fixed, not seen yet*
- [ ] A slider's value bubble covers its name or description `6:05` `11:32` `15:21` · *fixed, not seen yet*
- [ ] The chosen option in a greyed-out row can't be read `10:46` `24:47` · *fixed, not seen yet*
- [ ] Buttons lose their text for a moment when you pick a Dial-E preset `26:10` · *fixed, not seen yet*
- [ ] Settings that do nothing in the current mode still look usable `13:55` `23:19` `24:10` · *fixed, not seen yet*
- [ ] Advanced sliders nearly all sit at one third, with odd ranges `26:37` `28:00` · *fixed, not seen yet*
- [ ] Sliders that may go below zero start at 0 `27:10` · *fixed, not seen yet*
- [ ] Clock format and Art spin mode are typed in as code words instead of picked `27:12` · *fixed, not seen yet*
- [ ] "Save as a preset" is an empty box with no hint or button `26:19` **(?)** · *fixed, not seen yet*
- [ ] Super + Tab is set for two shortcuts, with no warning `14:41` · *fixed, not seen yet*
- [ ] Screen time shows "0 min", then "off"; its bars shoot over the text above `20:19` · *fixed, not seen yet*
- [ ] The hint on the Motion page is written over the dial preview `28:07` · *fixed, not seen yet*
- [ ] A tab stays coloured after you leave it `20:17` · *fixed, not seen yet*
- [ ] The side bar is cut off at the bottom of a small window `8:05` · *fixed, not seen yet*
- [ ] The terminal's Frame "Resize" shows no change `7:56` **(?)** · *fixed, not seen yet*
- [ ] The Fetch page doesn't match what fastfetch prints `10:17` **(?)** · *fixed, not seen yet*

## Settings app: wrong or unclear text

- [ ] Descriptions are cut off with "...": Frost `6:05`, Arrangement `13:55` `23:18`, Rim track `26:43`, the screenshot shortcut `14:43` · *fixed, not seen yet*
- [ ] Code notes are shown as descriptions: screenshots `19:37`, Dial-E's Advanced `26:37` `27:09` · *fixed, not seen yet*
- [ ] One description covers several settings, or describes its neighbour `19:39` `26:37` · *fixed, not seen yet*
- [ ] Many Hyprland descriptions only repeat the title `11:32` `12:14` · *fixed, not seen yet*
- [ ] "Gaps round a single window" is a switch but is described as a size `11:26` · *fixed, not seen yet*
- [ ] The Layout text always describes Infinite `12:53` · *fixed, not seen yet*
- [ ] Shortcuts show code names, and workspace shortcuts are under "Groups" `14:37` · *fixed, not seen yet*
- [ ] Modifier keys are in the wrong order: Main, Fourth, Second, Third `13:28` · *fixed, not seen yet*
- [ ] Texts talk of percent, but the boxes show 0 to 1 `26:18` · *fixed, not seen yet*
- [ ] Screenshot settings have numbers without units `19:38` · *fixed, not seen yet*
- [ ] "1 chars" `8:24`, "Flyingcards" `13:38`, a scheme just called "Theme" `15:09` · *fixed, not seen yet*
- [ ] Line thickness leaves out Sand mode `14:00` `24:03` · *fixed, not seen yet*
- [ ] Inner radius ratio quotes another value than the one in use `27:17` · *fixed, not seen yet*
- [ ] The lock screen's date choices show 16 December `18:38` **(?)** · *fixed, not seen yet*
- [ ] British and American spelling are mixed `24:09` · *fixed, not seen yet*
