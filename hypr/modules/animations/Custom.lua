-- Made in Settings → Motion (shared/settings; any shell opens it). It is
-- rewritten on every change there, so change it there. A leaf that isn't listed takes
-- its parent's values (wiki.hypr.land/configuring/core/animations).

hl.curve("wind", { type = "bezier", points = { {0, 0.512}, {0.454, 1.401} } })
hl.curve("winIn", { type = "bezier", points = { {0.881, 0.21}, {0.113, 1.4} } })
hl.curve("winOut", { type = "bezier", points = { {0.3, -0.3}, {0, 1} } })
hl.curve("liner", { type = "bezier", points = { {1, 1}, {1, 1} } })
hl.curve("spring", { type = "spring", mass = 0.8, stiffness = 551, damping = 28.4 })

hl.animation({ leaf = "global", enabled = true, speed = 10, bezier = "default" })
hl.animation({ leaf = "windows", enabled = true, speed = 2.75, bezier = "wind", style = "popin 59%" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 3.45, bezier = "winIn", style = "popin 80%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2.25, bezier = "winOut", style = "popin 80%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 2.75, bezier = "wind" })
hl.animation({ leaf = "layers", enabled = true, speed = 5, bezier = "wind" })
hl.animation({ leaf = "layersIn", enabled = false })
hl.animation({ leaf = "layersOut", enabled = false })
hl.animation({ leaf = "fade", enabled = true, speed = 5, bezier = "wind" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 5, bezier = "winIn" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 5, bezier = "winOut" })
hl.animation({ leaf = "fadeSwitch", enabled = true, speed = 5, bezier = "wind" })
hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 4, bezier = "winIn" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 4, bezier = "winOut" })
hl.animation({ leaf = "border", enabled = true, speed = 5.05, bezier = "winOut" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 3.6, bezier = "wind", style = "slide 94%" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 5, spring = "spring", style = "slidevert 100%" })
hl.animation({ leaf = "zoomFactor", enabled = true, speed = 6, bezier = "wind" })

hl.config({
    animations = { workspace_wraparound = false },
    misc = { animate_manual_resizes = true, animate_mouse_windowdragging = true },
})
