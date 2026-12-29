//@ pragma AppId dotfiles.clipboard
//@ pragma Env QS_NO_RELOAD_POPUP=1
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "settings"
import "settings/keynav.js" as Nav

// Clipboard: what you copied lately, in a window of its own, whichever shell runs, or none.
// cliphist keeps it (Hyprland's autostart stores each copy). Pick one and it's copied again
// (paste it with Ctrl+V); × takes one out of the history, Clear all (at the end, two clicks) all
// of it; Pause stops keeping copies until you want them again. Type to search; Enter copies the top one;
// the arrows go down the list, where Enter copies that one and Delete takes it out; Esc closes.
//
//   scripts/clipboard      Super + V ; again while it's open, it closes
//
// M3E, checked: a pinned 56 px search bar over a segmented list of one-line rows (56 px, 72 with
// a picture): the settings app's ListRow.
ShellRoot {
    id: app
    IpcHandler {
        target: "clipboard"
        function toggle(): void { Qt.exit(0) }
    }

    property var items: []              // { id, text, line, picture }
    property bool loaded: false
    // the newest 100; pictures are decoded where only you can read them, for their thumbnails
    readonly property string pictures: Quickshell.env("XDG_RUNTIME_DIR") + "/dotfiles-clipboard"
    Process {
        running: true
        command: ["bash", "-c", "umask 077; mkdir -p \"$1\"; cliphist list | head -n 100 | while IFS=$'\\t' read -r id text; do "
            + "case $text in '[[ binary data'*) [ -s \"$1/$id\" ] || cliphist decode \"$id\" > \"$1/$id\";; esac; "
            + "printf '%s\\t%s\\n' \"$id\" \"$text\"; done", "_", app.pictures]
        stdout: StdioCollector {
            onStreamFinished: {
                app.items = text.split("\n").filter(l => l.includes("\t")).map(l => {
                    const tab = l.indexOf("\t"), id = l.slice(0, tab), t = l.slice(tab + 1)
                    const pic = /^\[\[ binary data (\S+ \S+) (\w+) (\d+)x(\d+)/.exec(t)
                    return pic ? { id: id, line: l, picture: "file://" + app.pictures + "/" + id,
                                   text: "Picture, " + pic[3] + " × " + pic[4], about: pic[2].toUpperCase() + ", " + pic[1] }
                               : { id: id, line: l, picture: "", text: t, about: "" }
                })
                app.loaded = true
            }
        }
    }
    property string query: ""
    readonly property var shown: items.filter(i => i.text.toLowerCase().includes(query.toLowerCase().trim()))

    // what kind of thing was copied, for its icon
    function kind(t) {
        t = t.trim()
        return /^[a-z][a-z0-9+.-]*:\/\/\S+$/i.test(t) ? (t.startsWith("file:") ? "draft" : "link") : /^(~|\.{0,2})\/\S+$/.test(t) ? "draft"
            : /^#([0-9a-f]{3,4}|[0-9a-f]{6}|[0-9a-f]{8})$/i.test(t) ? "palette" : "notes"
    }
    function copy(it) {
        if (!it) return
        Sounds.play("tap")
        // detached: the copy outlives the window; the id goes in as an argument, never as code
        Quickshell.execDetached(["bash", "-c", "cliphist decode \"$1\" | wl-copy", "_", it.id])
        Qt.exit(0)
    }
    function remove(it) {
        Sounds.play("away")
        Quickshell.execDetached(["bash", "-c", "printf '%s\\n' \"$1\" | cliphist delete", "_", it.line])
        app.leaving = Object.assign({}, app.leaving, { [it.id]: true })
        closeUp.restart()
    }
    // the ones just taken out, while their rows close up
    property var leaving: ({})
    Timer { id: closeUp; interval: 200; onTriggered: { app.items = app.items.filter(i => !app.leaving[i.id]); app.leaving = ({}) } }
    // the pictures decoded for the thumbnails go too: cleared, nothing of it is left
    function clearAll() {
        Quickshell.execDetached(["bash", "-c", "cliphist wipe; rm -rf -- \"${XDG_RUNTIME_DIR:?}/dotfiles-clipboard\""])
        app.items = []
    }
    // copies are kept, or not for now (scripts/clip-store.sh looks for the flag)
    property bool paused: false
    readonly property string pauseFlag: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/clipboard-paused"
    Process { running: true; command: ["test", "-e", app.pauseFlag]; onExited: code => app.paused = code === 0 }
    function pause(on) { Quickshell.execDetached(on ? ["touch", "--", pauseFlag] : ["rm", "-f", "--", pauseFlag]); paused = on }
    property bool asking: false         // Clear all takes two clicks: the history doesn't come back
    Timer { id: stopAsking; interval: 4000; onTriggered: app.asking = false }

    FloatingWindow {
        id: win
        title: "Clipboard"
        visible: true
        implicitWidth: 560
        implicitHeight: 640
        minimumSize: Qt.size(360, 360)
        color: Colors.surface
        onClosed: Qt.exit(0)
        Shortcut { sequences: [StandardKey.Close, StandardKey.Quit, "Escape"]; onActivated: Qt.exit(0) }

        Page {
            id: page
            focus: true
            Window.onActiveFocusItemChanged: Nav.follow(page, Window)
            // the arrows (keynav.js), and typing on a row goes on in the search
            Keys.onPressed: e => {
                e.accepted = true
                if (Nav.keys(e, page, Window.activeFocusItem)) return
                if (!(e.modifiers & ~Qt.ShiftModifier) && /^[^\s\x00-\x1f\x7f]$/.test(e.text)) { bar.text += e.text; bar.focusInput() }
                else e.accepted = false
            }
            anchors.fill: parent
            anchors.margins: 16
            anchors.bottomMargin: 0
            header: [
                SearchBar {
                    id: bar
                    Layout.fillWidth: true
                    Layout.bottomMargin: 8
                    placeholder: "Search what you copied"
                    Component.onCompleted: focusInput()
                    onTextChanged: app.query = text
                    onAccepted: app.copy(app.shown.find(i => !app.leaving[i.id]))
                }
            ]
            Txt {
                visible: app.loaded && !app.shown.length
                Layout.fillWidth: true
                Layout.margins: 16
                role: "bodyMedium"
                wrapMode: Text.Wrap
                color: Colors.on_surface_variant
                text: app.items.length ? "Nothing you copied matches “" + app.query + "”."
                                       : app.paused ? "Copies aren't kept for now." : "Nothing copied yet. What you copy shows here."
            }
            Repeater {
                model: ScriptModel { objectProp: "id"; values: app.shown }
                ListRow {
                    id: row
                    required property var modelData
                    icon: app.kind(modelData.text)
                    image: modelData.picture
                    imageSize: 56
                    label: modelData.text
                    help: modelData.about
                    clickable: true
                    onClicked: app.copy(modelData)
                    readonly property bool going: !!app.leaving[modelData.id]
                    enabled: !going
                    clip: going
                    opacity: going ? 0 : 1
                    Layout.preferredHeight: going ? 0 : implicitHeight
                    Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
                    Behavior on Layout.preferredHeight { enabled: row.going; NumberAnimation { duration: Look.spatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial.bezier } }
                    // the keys go to the next one (the last: the one before)
                    function takeOut() {
                        if (activeFocus || cross.activeFocus) Nav.move(page, "down", row) || Nav.move(page, "up", row)
                        app.remove(modelData)
                    }
                    Keys.onDeletePressed: takeOut()
                    IconButton { id: cross; icon: "close"; tip: "Take it out of the history (Delete)"; onClicked: row.takeOut() }
                }
            }
            RowLayout {
                visible: app.loaded && app.query === ""
                Layout.alignment: Qt.AlignRight
                Layout.topMargin: 8
                spacing: 8
                Button { variant: app.paused ? "tonal" : "text"; text: app.paused ? "Paused: keep copies again" : "Pause"; onClicked: app.pause(!app.paused) }
                Button {
                    visible: app.items.length > 0
                    variant: "text"
                    text: app.asking ? "Clear all " + app.items.length + " for good" : "Clear all"
                    onClicked: { if (app.asking) { app.asking = false; app.clearAll() } else { app.asking = true; stopAsking.restart() } }
                }
            }
        }
    }
}
