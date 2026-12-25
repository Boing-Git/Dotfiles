local vars = require("modules.variables")

if vars.GameMode then
    hl.config({
        animations = {
            enabled = false
        }
    })
    return
end

local AnimateStyle = vars.AnimateStyle

local style_map = {
    expressive = "Expressive",
    spring = "Spring",
    springy = "Spring",
    jelly = "Jelly",
    flyingcards = "FlyingCards",
    snappy = "Snappy",
    cinematic = "Cinematic",
    minimal = "Minimal",
    fluid = "Fluid",
    aggressive = "Aggressive",
    elegant = "Elegant",
    playful = "Playful",
    elastic = "Elastic",
    swift = "Swift",
    relaxed = "Relaxed",
    slipstream = "slipStream",
    standard = "Standard",
    fluent = "Fluent",
    custom = "Custom",
    none = "None"
}

local style_lower = AnimateStyle and string.lower(AnimateStyle)
local module_name = style_map[style_lower]

-- Puffy's pill on a side (Left / Right) stacks its workspaces up and down, so they slide
-- vertically; it also sets where layers slide in from. Only while Puffy is the shell in use
-- (scripts/shell remembers it): Dial-E and Droplet have no pill.
local is_vert = false
local pill_dir = "top"
local home_dir = os.getenv("HOME") or "/home/boing"
local function read_file(path)
    local f = io.open(path, "r")
    if not f then return nil end
    local text = f:read("*a")
    f:close()
    return text
end
local state_dir = os.getenv("XDG_STATE_HOME") or (home_dir .. "/.local/state")
local shell = (read_file(state_dir .. "/dotfiles-shell") or ""):match("^%s*(.-)%s*$")
local content = shell == "puffy" and read_file(home_dir .. "/Dotfiles/puffy/theme/variables.js")
if content then
    if string.find(content, 'pillPosition%s*=%s*"Bottom"') or string.find(content, "pillPosition%s*=%s*'Bottom'") then
        pill_dir = "bottom"
    elseif string.find(content, 'pillPosition%s*=%s*"Left"') or string.find(content, "pillPosition%s*=%s*'Left'") then
        is_vert = true
        pill_dir = "left"
    elseif string.find(content, 'pillPosition%s*=%s*"Right"') or string.find(content, "pillPosition%s*=%s*'Right'") then
        is_vert = true
        pill_dir = "right"
    end
end

-- The vertical variant comes from the style itself, so a style is written once and the two
-- can't drift apart: its workspaces slide vertically, slide -> slidevert and slidefade N% ->
-- slidefadevert N% (shared/settings' live apply does the same).
local function vertical_style(style)
    if style == "slide" then return "slidevert" end
    if style == "slidefade" then return "slidefadevert" end
    local rest = type(style) == "string" and style:match("^slidefade(%s.+)$")
    return rest and ("slidefadevert" .. rest) or style
end
local workspace_leaves = { workspaces = true, workspacesIn = true, workspacesOut = true }

local function load_style(name)
    local module = "modules.animations." .. name
    if not is_vert then return require(module) end
    local animation = hl.animation
    hl.animation = function(spec)
        if type(spec) == "table" and workspace_leaves[spec.leaf] and spec.style then
            local copy = {}
            for k, v in pairs(spec) do copy[k] = v end
            copy.style = vertical_style(spec.style)
            spec = copy
        end
        return animation(spec)
    end
    local ok, err = pcall(require, module)
    hl.animation = animation
    if not ok then error(err, 0) end
end

load_style(style_lower == "custom" and "Custom" or module_name)

animations = {
    enabled = true,
}

-- Layer Animation Compatibility
local layer_styles = {
    jelly = "slide",
    flyingcards = "slide",
    relaxed = "fade",
    expressive = "fade",
    playful = "fade",
    elegant = "fade",
    minimal = "fade",
    spring = "fade",
    springy = "fade",
    snappy = "fade",
    swift = "fade",
    cinematic = "fade",
    fluent = "popin 75%",
    fluid = "fade",
    elastic = "fade",
    standard = "slide",
    aggressive = "fade",
    wind = "slide",
    slipstream = "slide",
    custom = "fade",
    none = "fade"
}

local current_layer_style = layer_styles[style_lower] or "fade"
if current_layer_style == "slide" then
    current_layer_style = "slide " .. pill_dir
end

local animated_layers = {
    "rofi", 
    "waybar", 
    "mako", 
    "dunst", 
    "swaync-control-center", 
    "swaync-notification-window", 
    "org.quickshell", 
    "gtk-layer-shell",
    "anyrun"
}

local layer_rules = {}
for _, layer in ipairs(animated_layers) do
    table.insert(layer_rules, "animation " .. current_layer_style .. ", " .. layer)
end
table.insert(layer_rules, "noanim, quickshell")
table.insert(layer_rules, "noanim, puffy")

hl.config({
    layerrule = layer_rules
})

-- what the Motion editor's extract.lua reads back: whether the vertical variant is in use
return { vertical = is_vert }
