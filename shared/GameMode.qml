pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Game mode, one switch for every shell: Hyprland's GameMode (hypr/modules/variables.lua).
// On, Hyprland drops blur, shadows, gaps and its animations and each shell its heavy effects
// (Puffy: the desktop widgets; Dial-E: liquid glass and the music on the album art; Droplet:
// the frosted circles and the music on the Media circle). Exactly one of game mode and quiet
// mode (lower CPU / GPU power, ~/Nixos quiet-mode.nix) is on: hypr/modules/hardware.lua
// switches quiet mode to the opposite of this on every config load.
//   GameMode.on        whether it's on (follows the file, whoever changed it)
//   GameMode.lowSpec   weak hardware, as Hyprland decided it (hypr/modules/hardware.lua): no blur, no glass
//   GameMode.toggle()  through omniformis, which reloads Hyprland and restarts the shell
Singleton {
    id: root

    property bool on: false

    FileView {
        path: Quickshell.env("HOME") + "/Dotfiles/hypr/modules/variables.lua"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.on = /^\s*GameMode\s*=\s*true/m.test(text())
    }

    property bool lowSpec: false
    FileView {
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/omniformis-low-spec"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.lowSpec = text().trim() === "1"
    }

    function toggle() {
        on = !on
        Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/omniformis", "hypr", "set", "GameMode", on ? "true" : "false"])
    }
}
