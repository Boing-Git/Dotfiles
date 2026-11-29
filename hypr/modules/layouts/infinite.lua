local bind = require("modules.keybind_engine").bind

--------------------------------------------------------------------------------
-- ## Infinite Layout
--
-- Every window floats on a canvas bigger than the screen, and you move around it
-- instead of tiling onto it. The keys run `omniformis canvas` (scripts/omniformis/src/
-- canvas.rs), a port of hyprland-infinite-desktop-v2 by Sarods2D
-- (https://github.com/sarodscommits/hyprland-infinitie-desktop-v2, MIT License).
--------------------------------------------------------------------------------

local vars = require("modules.variables")

-- the toggle's tiles are dwindle's. InfiniteSnap: a window dragged within 20 px of a neighbour's
-- or the screen's edge snaps to it, gaps_in / gaps_out apart (respect_gaps)
hl.config({
    general = {
        layout = "dwindle",
        snap = {
            enabled = vars.InfiniteSnap,
            window_gap = 20,
            monitor_gap = 20,
            respect_gaps = true,
        },
    },
})

-- new windows land on the canvas (centred: winrules.lua's center-all-floating)
hl.window_rule({
    name = "infinite-canvas",
    match = { class = ".*" },
    float = true,
})

local function canvas(args)
    return hl.dsp.exec_cmd("omniformis canvas " .. args)
end

-- Focus: centre the next window that way; the whole canvas pans to it (tiles: plain focus)
bind("InfiniteFocusLeftBind", canvas("focus left"))
bind("InfiniteFocusRightBind", canvas("focus right"))
bind("InfiniteFocusUpBind", canvas("focus up"))
bind("InfiniteFocusDownBind", canvas("focus down"))

-- Move the window a step; at the screen's edge the rest of the canvas comes the other way
bind("InfiniteMoveLeftBind", canvas("move left"), { repeating = true })
bind("InfiniteMoveRightBind", canvas("move right"), { repeating = true })
bind("InfiniteMoveUpBind", canvas("move up"), { repeating = true })
bind("InfiniteMoveDownBind", canvas("move down"), { repeating = true })

-- Resize from the window's right / bottom edge
bind("InfiniteShrinkWidthBind", canvas("resize left"), { repeating = true })
bind("InfiniteGrowWidthBind", canvas("resize right"), { repeating = true })
bind("InfiniteShrinkHeightBind", canvas("resize up"), { repeating = true })
bind("InfiniteGrowHeightBind", canvas("resize down"), { repeating = true })

-- Fill the screen but stay floating (fullscreen would sit under the other floating windows); again: back
bind("InfiniteFillBind", canvas("fill"))

-- The workspace between the canvas and tiles, each window back where it was
bind("InfiniteToggleBind", canvas("toggle"))

-- Hold and drag: the whole canvas follows the cursor until the button is let go
bind("InfinitePanBind", canvas("pan"))
bind("InfinitePanBind", canvas("pan --stop"), { release = true })

-- Zoom out: the whole canvas at once, drawn by the running shell (shared/CanvasOverview.qml);
-- windows keep their size, click one to go to it
bind("InfiniteOverviewBind", hl.dsp.exec_cmd("~/Dotfiles/scripts/shell ipc call canvas toggle"))
