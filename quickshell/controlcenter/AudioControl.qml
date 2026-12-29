import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../primitive"

// The Audio control of the control center: where the sound goes. The tile mutes /
// unmutes the output; the inner ring lists the outputs (speakers, HDMI, Bluetooth…),
// then the microphones, then every app that is playing, each showing which output it
// plays on. ControlCenter.qml uses `control`.
//
//   output pill  click: make it the default output    right-click: mute / unmute it
//   mic pill     click: make it the default input     right-click: mute / unmute it
//   app pill     click: send that app to the next output (cycles through them)    right-click: mute / unmute it
//                while it's at the mark the volume knob is its own
Item {
    id: audio

    required property var dial

    readonly property var sink: Sound.output

    // ── the app at the mark ── the volume knob turns it instead of the speaker (ControlCenter's volumeLevel)
    readonly property bool active: dial.open && !!dial.currentControl && dial.currentControl.key === "audio"
    readonly property var app: active ? Sound.apps[dial.innerIndex - Sound.outputs.length - Sound.inputs.length] || null : null
    QtObject {
        id: appLevel
        readonly property bool available: !!audio.app
        readonly property real value: audio.app ? Sound.volumeOf(audio.app) : 0
        readonly property bool muted: !!audio.app && Sound.mutedOf(audio.app)
        readonly property bool locked: false
        readonly property string icon: muted || value <= 0 ? "music_off" : "music_note"
        readonly property string subject: audio.app ? audio.app.name : ""
        function set(v) { if (audio.app) Sound.setVolume(audio.app, v) }
        function toggleMute() { if (audio.app) Sound.toggleMute(audio.app) }
    }

    // the output a stream is linked to right now (null while it isn't linked)
    function targetOf(s) {
        for (const g of Pipewire.linkGroups.values)
            if (g.source === s && g.target && !g.target.isStream) return g.target
        return null
    }

    // ── actions ──
    function toggleMute(n) { if (n && n.audio) n.audio.muted = !n.audio.muted }

    // send every stream of an app to the next output (after the one it plays on now).
    // WirePlumber moves a stream when its `target.object` metadata is set
    function cycleApp(list) {
        if (Sound.outputs.length === 0) return
        const cur = targetOf(list[0]) || sink
        const sinks = Sound.outputs
        const next = sinks[(sinks.indexOf(cur) + 1) % sinks.length]
        for (const s of list)
            mover.run(["pw-metadata", String(s.id), "target.object", next.name, "Spa:String"])
    }

    // runs the pw-metadata calls one after the other (one Process can't run two at once)
    QtObject {
        id: mover
        property var queue: []
        function run(cmd) { queue = queue.concat([cmd]); if (!proc.running) next() }
        function next() {
            if (queue.length === 0) return
            proc.command = queue[0]
            queue = queue.slice(1)
            proc.running = true
        }
    }
    Process {
        id: proc
        onExited: mover.next()
    }

    // the tile's icon: muted, or the kind of the output in use
    readonly property bool muted: !!(sink && sink.audio && sink.audio.muted)
    readonly property string tileIcon: !sink ? "volume_off" : muted ? "volume_off" : Sound.iconOf(sink)

    readonly property var control: ({
        key: "audio",
        label: "Audio",
        icon: audio.tileIcon,
        shape: "Clamshell",
        shapeSelected: "Bun",
        volume: appLevel,
        on: !!audio.sink && !audio.muted,
        toggle: () => audio.toggleMute(audio.sink),

        // outputs (the one in use first), then microphones, then the apps playing
        devices: () => {
            const outs = Sound.outputs
                .map(n => ({
                    label: Sound.nameOf(n),
                    icon: n.audio && n.audio.muted ? "volume_off" : Sound.iconOf(n),
                    shape: "Circle",
                    on: n === audio.sink,
                    status: n === audio.sink ? "connected" : "none",
                    activate: () => Sound.use(n),
                    secondary: () => audio.toggleMute(n)
                }))
                .sort((a, b) => b.on - a.on)

            const mics = Sound.inputs.map(n => ({
                label: Sound.nameOf(n),
                icon: n.audio && n.audio.muted ? "mic_off" : "mic",
                shape: "Circle",
                on: n === Sound.input,
                status: n === Sound.input ? "connected" : "none",
                activate: () => Sound.use(n),
                secondary: () => audio.toggleMute(n)
            }))

            // one pill per app (a game can open several streams), named "App → Output"
            const apps = Sound.apps.map(a => {
                const t = audio.targetOf(a.streams[0])
                return {
                    label: t ? a.name + " → " + Sound.nameOf(t) : a.name,
                    icon: Sound.mutedOf(a) ? "volume_off" : t ? Sound.iconOf(t) : "music_note",
                    badgeIcon: "swap_horiz",
                    shape: "Circle",
                    on: false,
                    status: "none",
                    activate: () => audio.cycleApp(a.streams),
                    secondary: () => Sound.toggleMute(a)
                }
            })

            return outs.concat(mics).concat(apps)
        }
    })
}
