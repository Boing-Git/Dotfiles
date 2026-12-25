import QtQuick
import QtQuick.Layouts
import Quickshell
import "settings"

// Make the overview video (Film.qml): of every shell or one, from the guide's pictures or live
Page {
    id: page
    readonly property var film: app.film
    note: "What the shells do differently, side by side, then every feature, one after the other, in your theme's colours. It has words, but no sound."

    ListRow {
        icon: "movie"
        label: "What's in it"
        help: film.only ? "One shell and its own features." : "Every shell, what works in all of them, and the apps."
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
        icon: "screen_record"
        label: "Record my screen"
        help: "Shows the real thing opening, where it can open by itself. Off: the guide's pictures."
        enabled: !film.busy
        opacity: enabled ? 1 : Look.disabled
        Toggle { anchors.verticalCenter: parent.verticalCenter; checked: film.live; Accessible.name: "Record my screen"; onToggled: v => film.live = v }
    }
    Row {
        Layout.margins: 16
        spacing: 8
        Button {
            visible: !film.busy
            icon: "movie"
            text: "Make the video"
            onClicked: {
                if (!film.live) { film.start(); return }
                app.ask = { title: "Record your screen?", icon: "screen_record", verb: "Record",
                    body: "The shells start one after the other and open everything by themselves, for about ten minutes. Leave the mouse and the keyboard alone until Guide says it's ready.\n\n"
                        + "What they show is in the video: your wallpaper, network names, what's playing, waiting notifications and how long you used each app. New notifications wait. Your shell and workspace come back at the end.",
                    run: () => film.start() }
            }
        }
        Button { visible: film.busy; variant: "tonal"; icon: "stop"; text: "Stop"; onClicked: film.stop() }
    }

    // ── how far it is, how it went ──
    ListRow {
        visible: film.busy
        icon: "hourglass_top"
        label: film.doing
        help: film.step === "cards" ? "Keep this window in sight for a moment." : "You can go to another page. Closing Guide stops it."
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
        help: film.made.replace(/\/[^/]*$/, "") + (film.missed ? "  ·  " + film.missed + (film.missed === 1 ? " feature" : " features") + " couldn't be recorded: pictures instead" : "")
        Button { anchors.verticalCenter: parent.verticalCenter; variant: "tonal"; icon: "play_arrow"; text: "Play"; onClicked: Quickshell.execDetached(["xdg-open", film.made]) }
        Button { anchors.verticalCenter: parent.verticalCenter; variant: "text"; text: "Folder"; onClicked: Quickshell.execDetached(["xdg-open", film.made.replace(/\/[^/]*$/, "")]) }
    }
    ListRow { visible: film.trouble !== ""; icon: "error"; label: "The video wasn't made"; help: film.trouble; helpColor: Colors.error }
}
