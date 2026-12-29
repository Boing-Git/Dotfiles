import QtQuick
import QtQuick.Layouts
import Quickshell
import "settings"

// Make the video of the shells being used (Film.qml), of every shell or one
Page {
    id: page
    readonly property var film: app.film
    note: "The shells being used, cut to music: a mouse and a keyboard open them, pick wallpapers, play the song and move windows, on your screen. No words and no cards."

    ListRow {
        icon: "movie"
        label: "What's in it"
        help: film.only ? "One shell's part." : "Every shell, one after the other."
        enabled: !film.busy
        opacity: enabled ? 1 : Look.disabled
        ButtonGroup {
            anchors.verticalCenter: parent.verticalCenter
            model: [{ id: "", label: "Everything" }].concat(app.index.shells.map(s => ({ id: s.id, label: s.name })))
            current: film.only
            onPicked: id => film.only = id
        }
    }
    ListRow {
        icon: "music_note"
        label: "Music"
        help: "Surface Tension, made for this video and free to share, like everything here."
        enabled: !film.busy
        opacity: enabled ? 1 : Look.disabled
        Toggle { anchors.verticalCenter: parent.verticalCenter; checked: film.music; Accessible.name: "Music"; onToggled: v => film.music = v }
    }
    Row {
        Layout.margins: 16
        spacing: 8
        Button {
            visible: !film.busy
            icon: "movie"
            text: "Make the video"
            onClicked: app.ask = { title: "Record your screen?", icon: "screen_record", verb: "Record",
                body: "The mouse and the keyboard work by themselves for a few minutes, on an empty workspace, and the music plays out loud. Leave them alone until Guide says it's ready.\n\n"
                    + "The video shows your wallpapers, your clock and the names of some of your apps. Watch it before you share it. Your shell, wallpaper, theme, volume and workspace come back at the end.",
                run: () => film.start() }
        }
        Button { visible: film.busy; enabled: !film.stopping; variant: "tonal"; icon: "stop"; text: "Stop"; onClicked: film.stop() }
    }

    // ── how far it is, how it went ──
    ListRow {
        visible: film.busy
        icon: "hourglass_top"
        label: film.doing
        help: "It goes on if you close Guide."
        under: [
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 4
                radius: 2
                color: Colors.secondary_container
                Accessible.role: Accessible.ProgressBar
                Accessible.name: Math.round(film.progress * 100) + " %"
                Rectangle {
                    width: Math.max(height, parent.width * film.progress)
                    height: parent.height
                    radius: 2
                    color: Colors.primary
                    Behavior on width { NumberAnimation { duration: Look.spatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial.bezier } }
                }
            }
        ]
    }
    ListRow {
        visible: film.made !== ""
        icon: "check_circle"
        label: film.made.split("/").pop()
        help: film.made.replace(/\/[^/]*$/, "")
        Button { anchors.verticalCenter: parent.verticalCenter; variant: "tonal"; icon: "play_arrow"; text: "Play"; onClicked: Quickshell.execDetached(["xdg-open", film.made]) }
        Button { anchors.verticalCenter: parent.verticalCenter; variant: "text"; text: "Folder"; onClicked: Quickshell.execDetached(["xdg-open", film.made.replace(/\/[^/]*$/, "")]) }
    }
    ListRow { visible: film.trouble !== ""; icon: "error"; label: "The video wasn't made"; help: film.trouble; helpColor: Colors.error }
}
