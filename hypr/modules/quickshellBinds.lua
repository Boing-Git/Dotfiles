local bind = require("modules.keybind_engine").bind

-- Bind each shortcut to the specific Quickshell global identifier
bind("QsLauncherBind", hl.dsp.global("quickshell:launcher"), { description = "Launcher" })
bind("QsScreenshotBind", hl.dsp.global("quickshell:screenshot"), { description = "Screenshot" })
bind("QsWallpaperBind", hl.dsp.global("quickshell:wallpaper"), { description = "Wallpaper" })
bind("QsColorSchemeBind", hl.dsp.global("quickshell:color_scheme"), { description = "Color Scheme" })
bind("QsControlCenterBind", hl.dsp.global("quickshell:control_center"), { description = "Control Center" })
bind("QsPowerMenuBind", hl.dsp.global("quickshell:power_menu"), { description = "Power Menu" })
bind("QsOverviewBind", hl.dsp.global("quickshell:overview"), { description = "Overview" })
bind("QsGameLibraryBind", hl.dsp.global("quickshell:game_library"), { description = "Game Library" })
-- apps of their own (shared/emoji, shared/clipboard, shared/lens): they open whichever shell runs, or none
bind("QsEmojiPickerBind", hl.dsp.exec_cmd("~/Dotfiles/scripts/emoji"), { description = "Emoji Picker" })
bind("QsClipboardBind", hl.dsp.exec_cmd("~/Dotfiles/scripts/clipboard"), { description = "Clipboard" })
bind("QsLensBind", hl.dsp.exec_cmd("~/Dotfiles/scripts/lens"), { description = "Circle to Search" })
bind("QsCheatSheetBind", hl.dsp.global("quickshell:cheat_sheet"), { description = "Keybind Cheat Sheet" })
