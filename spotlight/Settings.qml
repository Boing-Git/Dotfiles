pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Spotlight's settings, kept in ~/.local/state/spotlight/settings.json (the Settings app's Spotlight
// page writes them; watched, so a change shows at once). What every shell shares is in Shared.qml.
Singleton {
    id: root

    // how far down the screen the bar rests (a share of its height)
    property real place: 0.16
    // how far a piece turns as it comes and goes, in degrees
    property real turn: 30
    // the handle at the bottom of the screen that opens it with the mouse
    property bool handle: true
    // a wallpaper you scroll to is put up at once (false: only Enter or a click does)
    property bool liveWallpaper: false

    readonly property string state: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/spotlight"

    FileView {
        path: root.state + "/settings.json"
        printErrors: false
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            let o = {}
            try { o = JSON.parse(text()) || {} } catch (e) { /* none yet, or broken: the defaults */ }
            root.place = typeof o.place === "number" ? Math.max(0.04, Math.min(0.5, o.place)) : 0.16
            root.turn = typeof o.turn === "number" ? Math.max(0, Math.min(60, o.turn)) : 30
            root.handle = o.handle !== false
            root.liveWallpaper = o.liveWallpaper === true
        }
    }
}
