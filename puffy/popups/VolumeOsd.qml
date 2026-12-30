import QtQuick
import ".."
import Quickshell.Services.Pipewire

// The volume's OSD (LevelOsd.qml): the default output's volume; muting shows it too
LevelOsd {
    id: root
    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }
    readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null
    readonly property bool muted: audio?.muted ?? false
    level: audio?.volume ?? 0
    // PipeWire's first answers (as the shell starts, or on another output) are no change anyone made
    quiet: true
    onAudioChanged: { quiet = true; if (audio) known.restart() }
    Timer { id: known; interval: 1500; running: !!root.audio; onTriggered: root.quiet = false }
    icon: muted || level <= 0 ? "\uE04F" : level < 0.5 ? "\uE04D" : "\uE050"
    onMutedChanged: if (!quiet) triggerShow()
    onPicked: value => { if (root.audio) root.audio.volume = value }
}
