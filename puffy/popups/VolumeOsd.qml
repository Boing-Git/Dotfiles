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
    icon: muted || level <= 0 ? "\uE04F" : level < 0.5 ? "\uE04D" : "\uE050"
    onMutedChanged: triggerShow()
    onPicked: value => { if (root.audio) root.audio.volume = value }
}
