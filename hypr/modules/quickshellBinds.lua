local engine = require("modules.keybind_engine")
local bind = engine.bind
local vars = require("modules.variables")

-- Bind each shortcut to the specific Quickshell global identifier
bind("QsLauncherBind", hl.dsp.global("quickshell:launcher"), { description = "Launcher" })
bind("QsScreenshotBind", hl.dsp.global("quickshell:screenshot"), { description = "Screenshot" })
bind("QsControlCenterBind", hl.dsp.global("quickshell:control_center"), { description = "Control Center" })
bind("QsPowerMenuBind", hl.dsp.global("quickshell:power_menu"), { description = "Power Menu" })
-- (every shell has one; the Infinite layout's own overview takes the keys where it's on them: both would open)
local function keys(name) return (engine.resolve(engine.binds[name] or "") or ""):lower() end
if not (vars.Layout:lower() == "infinite" and keys("QsOverviewBind") == keys("InfiniteOverviewBind")) then
    bind("QsOverviewBind", hl.dsp.exec_cmd("~/Dotfiles/scripts/shell ipc call overview toggle"), { description = "Overview" })
end
-- apps of their own (shared/emoji, shared/clipboard, shared/lens): they open whichever shell runs, or none
bind("QsEmojiPickerBind", hl.dsp.exec_cmd("~/Dotfiles/scripts/emoji"), { description = "Emoji Picker" })
bind("QsClipboardBind", hl.dsp.exec_cmd("~/Dotfiles/scripts/clipboard"), { description = "Clipboard" })
bind("QsLensBind", hl.dsp.exec_cmd("~/Dotfiles/scripts/lens"), { description = "Circle to Search" })
-- (the Settings app's Theme page, and Guide's Keys page)
bind("QsColorSchemeBind", hl.dsp.exec_cmd("~/Dotfiles/scripts/settings theme"), { description = "Theme" })
bind("QsCheatSheetBind", hl.dsp.exec_cmd("~/Dotfiles/scripts/guide keys"), { description = "Every Shortcut" })
