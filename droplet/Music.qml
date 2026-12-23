pragma Singleton
import QtQuick
import Quickshell

// What's playing, as cava hears it (Cava.qml): the Media circle stretches with it (Bubble.qml,
// music.js). cava only runs while Droplet is out and something plays; without it (not
// installed, no sound server) the circle stays round.
Singleton {
    readonly property var levels: cava.levels
    Cava { id: cava; running: Tree.open && !!Tree.player && Tree.player.isPlaying && Settings.musicStretch > 0 && !Shared.reduceMotion && !GameMode.on }
}
