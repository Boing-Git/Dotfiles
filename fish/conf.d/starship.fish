# the prompt's colours: the file matugen writes
set -gx STARSHIP_CONFIG "$HOME/.config/color-schemes/current/starship.toml"

# set-theme.sh sends USR2 to every fish when the colours change: repaint the prompt. Without
# this handler the signal ends the shell (config.fish starts Starship itself)
function _reload_starship_prompt --on-signal USR2
    commandline -f repaint
end
