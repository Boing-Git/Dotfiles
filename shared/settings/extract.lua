-- Reads Hyprland animation styles for the Motion editor, the way Hyprland would read them:
-- the real files run with a stand-in `hl` that only records curves, animations and the
-- animation options, then everything is printed as JSON. Nothing reaches Hyprland.
--
--   lua extract.lua <hypr folder> active     what modules/animations.lua loads now (your
--                                             AnimateStyle, Game mode and the pill's side)
--   lua extract.lua <hypr folder> <Module>   one style file, e.g. Spring (modules/animations/Spring.lua)
--   lua extract.lua <hypr folder> list       the style files there are
local hyprDir, what = arg[1], arg[2]
if not hyprDir or not what then
    io.stderr:write("usage: lua extract.lua <hypr folder> active | list | <Module>\n")
    os.exit(2)
end
package.path = hyprDir .. "/?.lua;" .. package.path

-- ── JSON out ──
local function encode(v)
    local t = type(v)
    if t == "nil" then return "null" end
    if t == "boolean" then return tostring(v) end
    if t == "number" then
        if v ~= v or v == math.huge or v == -math.huge then return "null" end
        return string.format("%.10g", v)
    end
    if t == "string" then
        return '"' .. v:gsub('[%c"\\]', function(c)
            local map = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
            return map[c] or string.format("\\u%04x", c:byte())
        end) .. '"'
    end
    if t == "table" then
        if #v > 0 or next(v) == nil and getmetatable(v) == "array" then
            local out = {}
            for i = 1, #v do out[i] = encode(v[i]) end
            return "[" .. table.concat(out, ",") .. "]"
        end
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = tostring(k) end
        table.sort(keys)
        local out = {}
        for _, k in ipairs(keys) do out[#out + 1] = encode(k) .. ":" .. encode(v[k]) end
        return "{" .. table.concat(out, ",") .. "}"
    end
    return "null"
end
local function array(t) return setmetatable(t or {}, { __metatable = "array" }) end

if what == "list" then
    local names = array()
    local p = io.popen('ls -1 "' .. hyprDir:gsub('"', '\\"') .. '/modules/animations" 2>/dev/null')
    if p then
        for f in p:lines() do
            local n = f:match("^(.-)%.lua$")
            if n then names[#names + 1] = n end
        end
        p:close()
    end
    print(encode({ styles = names }))
    return
end

-- ── what the files say ──
local out = { curves = {}, order = array(), leaves = {}, options = {}, problems = array(), loaded = array() }

local function problem(msg) out.problems[#out.problems + 1] = msg end

local function addCurve(name, spec)
    if type(name) ~= "string" or type(spec) ~= "table" then return problem("hl.curve: unexpected arguments") end
    local c
    if spec.type == "spring" then
        c = { type = "spring", mass = tonumber(spec.mass), stiffness = tonumber(spec.stiffness),
              damping = tonumber(spec.damping or spec.dampening) }
    elseif spec.type == "bezier" and type(spec.points) == "table" then
        local a, b = spec.points[1] or {}, spec.points[2] or {}
        c = { type = "bezier", points = array({ tonumber(a[1]), tonumber(a[2]), tonumber(b[1]), tonumber(b[2]) }) }
    else
        return problem('hl.curve("' .. name .. '"): unknown curve type')
    end
    if not out.curves[name] then out.order[#out.order + 1] = name end
    out.curves[name] = c
end

local function addLeaf(spec)
    if type(spec) ~= "table" or type(spec.leaf) ~= "string" then return problem("hl.animation: no leaf") end
    local v = { enabled = spec.enabled ~= false and spec.enabled ~= 0 }
    if v.enabled then
        v.speed = tonumber(spec.speed)
        v.curve = spec.bezier or spec.spring or spec.curve
        v.style = spec.style or ""
    end
    out.leaves[spec.leaf] = v
end

-- hl.config: the animation options, plus the older string form some styles still use
--   bezier = { "name, x0, y0, x1, y1" }   animation = { "leaf, on, speed, curve[, style]" }
local function config(t)
    if type(t) ~= "table" then return end
    if type(t.animations) == "table" then
        for k, v in pairs(t.animations) do out.options[k] = v end
    end
    if type(t.misc) == "table" then
        for _, k in ipairs({ "animate_manual_resizes", "animate_mouse_windowdragging" }) do
            if t.misc[k] ~= nil then out.options[k] = t.misc[k] end
        end
    end
    if type(t.bezier) == "table" then
        for _, s in ipairs(t.bezier) do
            local n, a, b, c, d = tostring(s):match("^%s*([^,%s]+)%s*,%s*([-%d.]+)%s*,%s*([-%d.]+)%s*,%s*([-%d.]+)%s*,%s*([-%d.]+)")
            if n then addCurve(n, { type = "bezier", points = { { tonumber(a), tonumber(b) }, { tonumber(c), tonumber(d) } } })
            else problem("bezier: can't read \"" .. tostring(s) .. "\"") end
        end
    end
    if type(t.animation) == "table" then
        for _, s in ipairs(t.animation) do
            local parts = {}
            for p in tostring(s):gmatch("[^,]+") do parts[#parts + 1] = p:match("^%s*(.-)%s*$") end
            if #parts >= 2 then
                addLeaf({ leaf = parts[1], enabled = parts[2] ~= "0", speed = tonumber(parts[3]),
                          bezier = parts[4], style = parts[5] })
            end
        end
    end
end

-- anything else hl offers is a harmless no-op (dispatchers, rules, queries)
local nothing
nothing = setmetatable({}, { __index = function() return nothing end, __call = function() return nothing end })
_G.hl = setmetatable({ curve = addCurve, animation = addLeaf, config = config,
                       get_monitors = function() return {} end },
                     { __index = function() return nothing end })

-- note which style module gets loaded (animations.lua picks it from AnimateStyle)
local realRequire = require
_G.require = function(name)
    local style = type(name) == "string" and name:match("^modules%.animations%.(.+)$")
    if style then out.loaded[#out.loaded + 1] = style end
    return realRequire(name)
end

local ok, err
if what == "active" then
    ok, err = pcall(require, "modules.animations")
    -- animations.lua returns { vertical }: Puffy's pill on a side turns the workspace slides
    if ok and type(err) == "table" then out.vertical = err.vertical == true end
    local vok, vars = pcall(realRequire, "modules.variables")
    if vok and type(vars) == "table" then
        out.style = vars.AnimateStyle
        out.gameMode = vars.GameMode == true
    end
else
    if not what:match("^[%w_%-]+$") then problem("not a style name: " .. what) else
        ok, err = pcall(require, "modules.animations." .. what)
    end
end
if ok == false then problem(tostring(err)) end
print(encode(out))
