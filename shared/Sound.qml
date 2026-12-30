pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire

// Where sound goes, and each app's own volume, for every shell's sound page.
//
//   Sound.outputs, Sound.inputs      the speakers and the microphones; Sound.output, Sound.input: the ones in use
//   Sound.nameOf(n), Sound.iconOf(n), Sound.use(n)
//   Sound.apps                       what plays now, one per app: { name, streams }
//   Sound.volumeOf(app), Sound.setVolume(app, 0..1), Sound.mutedOf(app), Sound.toggleMute(app)
//   Sound.repeatIcon(player), Sound.repeatNext(player)    a player's repeat: off, the list, the track
Singleton {
    id: root

    // (a node's volume and properties are only known while it is tracked)
    readonly property var nodes: Pipewire.nodes.values
    PwObjectTracker { objects: root.nodes }
    function kind(n) { return n && n.properties ? String(n.properties["media.class"] || "") : "" }

    readonly property var outputs: nodes.filter(n => n.audio && n.isSink && !n.isStream)
    readonly property var inputs: nodes.filter(n => n.audio && !n.isSink && !n.isStream)
    readonly property var output: Pipewire.defaultAudioSink
    readonly property var input: Pipewire.defaultAudioSource
    function use(n) { if (n.isSink) Pipewire.preferredDefaultAudioSink = n; else Pipewire.preferredDefaultAudioSource = n }

    // the short name: the nick ("Odyssey G40B"), else the description, else the node's own
    function nameOf(n) { return n ? n.nickname || n.description || n.name : "" }
    function iconOf(n) {
        if (!n) return "volume_off"
        if (!n.isSink) return "mic"
        const p = n.properties || {}
        const name = String(n.name || "")
        const form = String(p["device.form-factor"] || ""), bus = String(p["device.bus"] || p["device.api"] || "")
        if (form === "headphone" || form === "headset" || name.indexOf("bluez") === 0 || bus.indexOf("bluez") === 0) return "headphones"
        if (name.indexOf("hdmi") >= 0 || name.indexOf("displayport") >= 0) return "tv"
        return bus === "usb" ? "speaker_group" : "speaker"
    }

    // (an app that records is a stream too, and a game can open several. One that hasn't said its kind yet waits)
    readonly property var apps: {
        const byName = {}
        for (const s of nodes.filter(n => n.audio && n.isStream && kind(n) !== "" && kind(n) !== "Stream/Input/Audio")) {
            const p = s.properties || {}
            const name = String(p["application.name"] || s.description || s.name || "App")
            ;(byName[name] = byName[name] || []).push(s)
        }
        return Object.keys(byName).sort().map(k => ({ name: k, streams: byName[k] }))
    }
    function volumeOf(app) { return Math.min(1, Math.max(0, ...app.streams.map(s => s.audio ? s.audio.volume : 0))) }
    function mutedOf(app) { return app.streams.every(s => s.audio && s.audio.muted) }
    function setVolume(app, v) {
        for (const s of app.streams) if (s.audio) { s.audio.muted = false; s.audio.volume = Math.max(0, Math.min(1, v)) }
    }
    function toggleMute(app) {
        const to = !mutedOf(app)
        for (const s of app.streams) if (s.audio) s.audio.muted = to
    }

    function repeatIcon(player) { return player && player.loopState === MprisLoopState.Track ? "repeat_one" : "repeat" }
    function repeats(player) { return !!player && player.loopState !== MprisLoopState.None }
    function repeatNext(player) {
        player.loopState = player.loopState === MprisLoopState.None ? MprisLoopState.Playlist
            : player.loopState === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
    }
}
