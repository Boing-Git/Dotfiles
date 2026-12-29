# Vim keys that stay in place, for a VSCodium whose settings Home Manager writes (they are
# read-only then, so `omniformis vim-keys` can't put the map in). See docs/keyboard.md.
#
#   imports = [ inputs.omniformis.homeManagerModules.vim-keys ];
#
# The layout is Hyprland's KeyboardLayout (hypr/modules/variables.lua), its first one: this map
# can't follow a switch between two layouts. A change comes with the next rebuild.
{ lib, pkgs, ... }:
let
  # the same script and settings as the running desktop, laid out as in the repo
  made = pkgs.runCommand "vim-keys" { nativeBuildInputs = [ pkgs.python3 pkgs.libxkbcommon ]; } ''
    mkdir -p repo/scripts/parts repo/hypr/modules $out
    cp ${../scripts/parts/vimkeys.py} repo/scripts/parts/vimkeys.py
    cp ${../hypr/modules/variables.lua} repo/hypr/modules/variables.lua
    export HOME=$PWD
    python3 repo/scripts/parts/vimkeys.py langmap | tr -d '\n' > $out/langmap
    python3 repo/scripts/parts/vimkeys.py list-keys > $out/list-keys.json
  '';
  on = builtins.match ".*\n[[:space:]]*VimKeysInPlace = false.*" (builtins.readFile ../hypr/modules/variables.lua) == null;
in
{
  programs.vscode.profiles.default = lib.mkIf on {
    userSettings."vim.langmap" = lib.mkDefault (builtins.readFile "${made}/langmap");
    keybindings = builtins.fromJSON (builtins.readFile "${made}/list-keys.json");
  };
}
