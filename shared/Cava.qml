import QtQuick
import Quickshell
import Quickshell.Io

// What's playing, as cava hears it (the dotfiles' cava/cava-raw.ini: 24 bars, the lowest pitch
// first, 0..1), while `running`; [] otherwise. Without cava (not installed, no sound server) it
// stays []. Droplet's Music.qml and Dial-E's album art (controlcenter/MediaPlayer.qml) read it;
// one copy, linked next to each.
Scope {
    id: root

    property bool running: false
    property var levels: []
    onRunningChanged: if (!running) levels = []

    Process {
        running: root.running
        command: ["cava", "-p", Quickshell.shellDir + "/../cava/cava-raw.ini"]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: data => {
                const v = data.split(";").filter(p => p !== "").map(p => Math.max(0, Math.min(100, parseInt(p) || 0)) / 100)
                if (v.length > 0) root.levels = v
            }
        }
    }
}
