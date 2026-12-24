--------------------------------------------------------------------------------
-- Free Hand (docs/screen-ai.md; its command is also screenpilot): the AI that sees the screen and can act
--
-- STOP and resume are Hyprland's own binds, so they work whatever has the focus, in every
-- submap (submap_universal) and while an input inhibitor such as the lock is up (locked).
-- Hyprland runs binds only for real keyboards, never for the AI's virtual one, so the AI can't
-- press any of these. Without it installed the binds do nothing.
--------------------------------------------------------------------------------

local bind = require("modules.keybind_engine").bind
local sp = "screenpilot "

bind("ScreenpilotStopBind", hl.dsp.exec_cmd(sp .. "stop"),
    { description = "Stop the screen AI", submap_universal = true, locked = true })
bind("ScreenpilotResumeBind", hl.dsp.exec_cmd(sp .. "resume"),
    { description = "Resume the screen AI", submap_universal = true, locked = true })
-- Asking and acting go through the running shell's own AI prompt (the assistant, Super + A),
-- which hands the screen AI anything about the screen: one prompt holds every AI
local prompt = "~/Dotfiles/scripts/shell ipc call assistant toggle"
bind("ScreenpilotAskBind", hl.dsp.exec_cmd(prompt), { description = "Ask the AI (it sees the screen too)" })
bind("ScreenpilotActBind", hl.dsp.exec_cmd(prompt), { description = "Let the AI act on the screen" })
bind("ScreenpilotSayBind", hl.dsp.exec_cmd(sp .. "say --selection"), { description = "Read the selection aloud" })
bind("ScreenpilotSandboxBind", hl.dsp.workspace.toggle_special("screenpilot"), { description = "Show the screen AI's desktop" })

-- (The overlay is kept out of the model's screenshots by the daemon itself: no_screen_share on
-- a layer does not hide it from grim on Hyprland 0.57.)

-- The AI's cursor is hidden for each screenshot: without a fade-out, or it is still in the picture
hl.layer_rule({
    name = "screenpilot-cursor",
    match = { namespace = "^screenpilot-cursor$" },
    no_anim = true,
})

-- The sandbox (a nested sway; its window's class is wlroots) lives in its own special
-- workspace and keeps drawing while hidden, or the AI's screenshots of it would hang
hl.window_rule({
    name = "screenpilot-sandbox",
    match = { class = "^wlroots$" },
    workspace = "special:screenpilot silent",
    render_unfocused = true,
})
