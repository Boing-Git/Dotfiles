//@ pragma AppId dotfiles.emoji
//@ pragma Env QS_NO_RELOAD_POPUP=1
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "settings"

// Emoji: pick one and it's copied (paste it with Ctrl+V), in a window of its own, whichever shell
// runs, or none. Type to search by name, alias or tag; Enter picks the one that's marked, the
// arrows move the mark (left and right from the end of what you typed), Page Up and Page Down a screen; Esc closes.
//
//   scripts/emoji          Super + . ; again while it's open, it closes
//
// M3E, checked: a 56 px search bar (surface container high, full round) over a grid of 56 px
// cells; the marked one filled in secondary container, hover 8 %, pressed 10 %, 12 px corners.
ShellRoot {
    id: app
    IpcHandler {
        target: "emoji"
        function toggle(): void { Qt.exit(0) }
    }

    property var all: []
    FileView {
        path: Quickshell.shellDir + "/emojis.json"
        onLoaded: { try { app.all = JSON.parse(text()) } catch (e) { app.all = [] } }
    }
    property string query: ""
    readonly property var words: query.toLowerCase().split(/\s+/).filter(w => w !== "")
    readonly property var shown: words.length === 0 ? all : all.filter(e => {
        const s = [e.description].concat(e.aliases || [], e.tags || []).join(" ").toLowerCase()
        return words.every(w => s.includes(w))
    })
    readonly property var marked: shown[grid.currentIndex] || null

    function pick(e) {
        if (!e) return
        Sounds.play("tap")
        Quickshell.execDetached(["wl-copy", e.emoji])       // detached: the copy outlives the window
        Qt.exit(0)
    }

    FloatingWindow {
        id: win
        title: "Emoji"
        visible: true
        implicitWidth: 560
        implicitHeight: 600
        minimumSize: Qt.size(360, 360)
        color: Colors.surface
        onClosed: Qt.exit(0)
        Shortcut { sequences: [StandardKey.Close, StandardKey.Quit, "Escape"]; onActivated: Qt.exit(0) }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12
            SearchBar {
                id: bar
                Layout.fillWidth: true
                placeholder: "Search emoji"
                Component.onCompleted: focusInput()
                onTextChanged: { app.query = text; grid.currentIndex = 0 }
                onAccepted: app.pick(app.marked)
                Keys.onDownPressed: grid.moveCurrentIndexDown()
                Keys.onUpPressed: grid.moveCurrentIndexUp()
                Keys.onLeftPressed: grid.moveCurrentIndexLeft()
                Keys.onRightPressed: grid.moveCurrentIndexRight()
                Keys.onPressed: e => grid.page(e)
            }
            GridView {
                id: grid
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                cellWidth: width / Math.max(1, Math.floor(width / 56))
                cellHeight: 56
                model: app.shown
                activeFocusOnTab: true
                // the mark slides to the next one
                highlight: Item { Rectangle { anchors.fill: parent; anchors.margins: 2; radius: Look.cornerMedium; color: Colors.secondary_container } }
                highlightMoveDuration: Shared.reduceMotion ? 0 : 120
                function page(e) {
                    const by = Math.max(1, Math.floor(height / cellHeight) - 1) * Math.round(width / cellWidth)
                    if (e.key === Qt.Key_PageDown) currentIndex = Math.min(count - 1, currentIndex + by)
                    else if (e.key === Qt.Key_PageUp) currentIndex = Math.max(0, currentIndex - by)
                    else return
                    e.accepted = true
                }
                Keys.onPressed: e => {
                    page(e)
                    // typing goes on in the search
                    if (!e.accepted && !(e.modifiers & ~Qt.ShiftModifier) && /^[^\s\x00-\x1f\x7f]$/.test(e.text)) { bar.text += e.text; bar.focusInput(); e.accepted = true }
                }
                Keys.onReturnPressed: app.pick(app.marked)
                Keys.onEnterPressed: app.pick(app.marked)
                Keys.onSpacePressed: app.pick(app.marked)
                Accessible.role: Accessible.List
                Accessible.name: "Emoji"
                delegate: Item {
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property bool current: GridView.isCurrentItem
                    width: grid.cellWidth
                    height: grid.cellHeight
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.description
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: Look.cornerMedium
                        color: "transparent"
                        // the state layer: hover, press
                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: cell.current ? Colors.on_secondary_container : Colors.on_surface
                            opacity: hit.pressed ? Look.pressed : hit.containsMouse ? Look.hover : 0
                            Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
                        }
                        FocusRing { corner: Look.cornerMedium; shown: grid.activeFocus && cell.current }
                    }
                    // (plain Text: a colour emoji is a picture in its font, not letters)
                    Text {
                        anchors.centerIn: parent
                        text: cell.modelData.emoji
                        font.pixelSize: 32
                        scale: hit.pressed ? 0.9 : hit.containsMouse && !Shared.reduceMotion ? 1.15 : 1
                        Behavior on scale { NumberAnimation { duration: Look.pop.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.pop.bezier } }
                    }
                    MouseArea {
                        id: hit
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: app.pick(cell.modelData)
                    }
                }
            }
            // what the marked one is called, so a search can be checked before Enter
            Txt {
                Layout.fillWidth: true
                Layout.leftMargin: 8
                role: "bodyMedium"
                elide: Text.ElideRight
                color: Colors.on_surface_variant
                text: app.marked ? app.marked.emoji + "   " + app.marked.description + "  ·  Enter copies it"
                    : app.all.length ? "No emoji matches “" + app.query + "”." : ""
            }
        }
    }
}
