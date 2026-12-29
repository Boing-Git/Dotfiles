
-------------------
---- AUTOSTART ----
-------------------
local vars = require("modules.variables")

-- See https://wiki.hypr.land/Configuring/Basics/Autostart/

-- Autostart necessary processes (like notifications daemons, status bars, etc.)
-- Or execute your favorite apps at launch like this:
--
 hl.on("hyprland.start", function () 
    -- the login unlocks GNOME's keyring, but its daemon quits after two minutes if nothing in the
    -- session has started it (GNOME does this itself), and then apps ask for the password
    hl.exec_cmd("command -v gnome-keyring-daemon && gnome-keyring-daemon --start --components=secrets")
    hl.exec_cmd("hyprctl setcursor " .. vars.cursor_theme .. " " .. tostring(vars.env_hyprcursor_size))
    -- the clipboard history (cliphist), pausable from the shells' Clipboard tile
    hl.exec_cmd("wl-paste --type text --watch ~/Dotfiles/scripts/clip-store.sh")
    hl.exec_cmd("wl-paste --type image --watch ~/Dotfiles/scripts/clip-store.sh")
    hl.exec_cmd("awww-daemon --format xrgb")
    hl.exec_cmd("sleep 1 && awww restore")
    -- the chosen shell (Dial-E, Puffy, Droplet or Spotlight): scripts/shell remembers which
    hl.exec_cmd("~/Dotfiles/scripts/shell start")
    -- screen time: how long each app is used, for every shell (scripts/parts/screentime.py)
    hl.exec_cmd("~/Dotfiles/scripts/dotfiles screentime daemon")
    -- the equalizer (Settings → All shells), on again if it was on (scripts/equalizer)
    hl.exec_cmd("~/Dotfiles/scripts/equalizer restore")
    hl.exec_cmd("hypridle")
    -- vim keys in the same places on any keyboard layout (scripts/parts/vimkeys.py)
    hl.exec_cmd("~/Dotfiles/scripts/dotfiles vim-keys")
    -- the Guide app, only when Settings → Guide → Open at the next login is on
    hl.exec_cmd("~/Dotfiles/scripts/guide --login")
 end)

-- the layout can have changed
hl.on("config.reloaded", function ()
    hl.exec_cmd("~/Dotfiles/scripts/dotfiles vim-keys")
end)

-- A monitor that comes back (a DisplayPort monitor does after a suspend or a long sleep) got
-- a black wallpaper: awww-daemon paints a new output black until it is told to restore
hl.on("monitor.added", function ()
    hl.exec_cmd("sleep 1 && awww restore")
end)
