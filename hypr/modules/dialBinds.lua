local bind = require("modules.keybind_engine").bind

-- Each bind is an IPC call to the shell that runs now, through the switcher (scripts/shell
-- finds its instance). A plain `qs ipc call` only reaches a shell started from
-- ~/.config/quickshell, and the switcher starts them from the repo's folders
local dial = "~/Dotfiles/scripts/shell ipc call "

bind("DialWallpaperBind", hl.dsp.exec_cmd(dial .. "wallpaper toggle"), { description = "Wallpapers" })
bind("DialAppsBind", hl.dsp.exec_cmd(dial .. "apps toggle"), { description = "App Launcher Dial" })
-- the desktop clock's timer, stopwatch and alarm
bind("DialClockBind", hl.dsp.exec_cmd(dial .. "widgets clock"), { description = "Clock Timer and Alarm" })
bind("DialCenterBind", hl.dsp.exec_cmd(dial .. "center toggle"), { description = "Control Center Dial" })
bind("DialPowerBind", hl.dsp.exec_cmd(dial .. "power toggle"), { description = "Power Menu Dial" })
-- the shell's screenshot tool, or with no shell the whole screen in Satty (scripts/screenshot)
bind("DialScreenshotBind", hl.dsp.exec_cmd("~/Dotfiles/scripts/screenshot"), { description = "Screenshot Tool" })
bind("DialLockBind", hl.dsp.exec_cmd(dial .. "lock lock"), { description = "Lock Screen" })
-- the Settings app (shared/settings), at the page of whichever shell runs
bind("SettingsBind", hl.dsp.exec_cmd("~/Dotfiles/scripts/settings \"$(~/Dotfiles/scripts/shell current)\""), { description = "Settings" })
-- the Guide app (shared/guide), whichever shell runs, or none
bind("GuideBind", hl.dsp.exec_cmd("~/Dotfiles/scripts/guide"), { description = "Guide" })
bind("WallmakerBind", hl.dsp.exec_cmd("~/Dotfiles/scripts/wallmaker"), { description = "Wallpaper Maker" })
