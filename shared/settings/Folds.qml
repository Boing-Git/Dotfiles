pragma Singleton
import QtQuick
import QtCore
import Quickshell

// Which "More" rows of the settings pages are open (SettingsList.qml): each stays as you left it
QtObject {
    id: folds
    readonly property var open: { try { return JSON.parse(kept.open) } catch (e) { return {} } }
    function toggle(key) {
        const next = Object.assign({}, open)
        if (next[key]) delete next[key]; else next[key] = true
        kept.open = JSON.stringify(next)
    }
    readonly property Settings kept: Settings {
        location: "file://" + (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/dotfiles-settings-open.conf"
        property string open: "{}"
    }
}
