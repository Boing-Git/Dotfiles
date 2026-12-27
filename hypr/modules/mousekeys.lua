--------------------------------------------------------------------------------
-- The mouse from the keyboard: the arrow keys with modifiers move the cursor and turn the wheel,
-- Return clicks and right-clicks (held, it drags). The keys are in keybinds.lua, the pointer they
-- move in scripts/mouse-keys, which is told here what is held.
--------------------------------------------------------------------------------

local bind = require("modules.keybind_engine").bind

-- its number only grows, over a reload too: an older message that comes late is ignored
local number = os.time() * 1000
local held = {}
local started = false       -- the first message goes through the script, which starts it when it doesn't run
local pipe = (os.getenv("XDG_RUNTIME_DIR") or "") .. "/dotfiles-mouse-keys"

-- its pipe is there while it runs ("r+" never waits for the other end)
local function send(message)
    local out = io.open(pipe, "r+")
    if not out then return false end
    out:write(message, "\n")
    out:close()
    return true
end

local function tell()
    number = number + 1
    local message = string.format("%d", number)
    for key in pairs(held) do
        message = message .. " " .. key
    end
    if not (started and send(message)) then
        hl.exec_cmd("~/Dotfiles/scripts/mouse-keys " .. message)
        started = true
    end
end

-- a reload while a key was held: let go of it
send(string.format("%d", number))

-- The app under the cursor takes a click for a plain one, not Ctrl + Alt + click: letting go of a
-- key no keyboard has (code 248) with no modifiers is how Hyprland tells it that none is down.
local function plain()
    hl.dispatch(hl.dsp.send_key_state({ mods = "", key = "code:248", state = "up" }))
end

local function mouse(name, key, description, is_plain)
    -- transparent: without it Hyprland drops the release of a key that was still held while another
    -- key changed (a second arrow, or the modifiers let go first), and the cursor never stops
    bind(name, function()
        held[key] = nil
        tell()
    end, { release = true, transparent = true })
    bind(name, function()
        if is_plain then plain() end
        held[key] = true
        tell()
    end, { description = description })
end

mouse("MouseLeftBind", "left", "Move the cursor left")
mouse("MouseRightBind", "right", "Move the cursor right")
mouse("MouseUpBind", "up", "Move the cursor up")
mouse("MouseDownBind", "down", "Move the cursor down")
mouse("MouseClickBind", "click", "Click (hold to drag)", true)
mouse("MouseRightClickBind", "right-click", "Right-click", true)
mouse("MouseMiddleClickBind", "middle-click", "Middle-click", true)
mouse("MouseWheelUpBind", "wheel-up", "Scroll up", true)
mouse("MouseWheelDownBind", "wheel-down", "Scroll down", true)
mouse("MouseWheelLeftBind", "wheel-left", "Scroll left", true)
mouse("MouseWheelRightBind", "wheel-right", "Scroll right", true)
