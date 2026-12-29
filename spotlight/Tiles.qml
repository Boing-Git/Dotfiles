import QtQuick
import Quickshell
import Quickshell.Wayland

// A panel's list as tiles side by side: a big symbol with its name under it (Power, Workspaces, Shells), or, for a
// window, the window itself as it is now, whole and in its own shape. As many in a line as the item says (`tiles`).
//   a row's own, beside what every list has:
//     say     what's written on it, when the symbol says the rest ("Here")
//     apps    the icons of what's in it, small (a workspace)
//     window  the window to show (a Toplevel)
Picker {
    id: list

    readonly property real gap: 4
    readonly property bool windows: rows.length > 0 && !!rows[0].window
    readonly property real wide: Math.floor((width - (columns - 1) * gap) / columns)
    high: rows.length === 0 ? emptyHigh : grid.implicitHeight
    function cut(room) { return Math.min(high, room) }
    onReveal: i => {
        const t = cells.itemAt(i)
        if (t) view.contentY = Math.max(0, Math.min(Math.max(0, view.contentHeight - view.height), Math.max(t.y + t.height - view.height, Math.min(view.contentY, t.y))))
    }
    onBumped: d => { nudge.stop(); nudge.from = -d * 8; nudge.start() }

    Flickable {
        id: view
        anchors.fill: parent
        clip: true
        contentHeight: grid.implicitHeight
        interactive: contentHeight > height + 1
        transform: Translate { id: shift }
        NumberAnimation { id: nudge; target: shift; property: "x"; to: 0; duration: Ease.control.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Ease.control.bezier }
        Grid {
            id: grid
            columns: list.columns
            spacing: list.gap
            Repeater {
                id: cells
                model: ScriptModel { values: list.rows.map(r => r.key) }
                Rectangle {
                    id: tile
                    required property string modelData
                    required property int index
                    readonly property var r: list.byKey[modelData] || ({ key: "", title: "" })
                    readonly property bool on: !!r.on
                    readonly property bool asks: list.sure === r.key
                    readonly property bool focused: list.at === index
                    readonly property color ink: asks ? Colors.on_error_container : on ? Colors.ink(Colors.on_primary_container, Colors.primary_container) : Colors.on_surface
                    width: list.wide
                    // (as high as its words need, and its neighbours the same)
                    readonly property real need: list.windows ? 10 + 118 + 8 + Math.max(24, title.implicitHeight) + 10 : Math.max(96, words.implicitHeight + 62)
                    height: {
                        const from = index - index % list.columns
                        let most = need
                        for (let i = from; i < Math.min(cells.count, from + list.columns); i++) { const t = cells.itemAt(i); if (t) most = Math.max(most, t.need) }
                        return most
                    }
                    // round when it's the one, or pressed; else a corner of the panel's own where it lies in one
                    readonly property int last: list.rows.length - 1
                    readonly property bool round: (on && !list.windows) || hit.pressed || asks
                    function corner(there) { return round ? 28 : there ? 24 : 8 }
                    topLeftRadius: corner(index === 0)
                    topRightRadius: corner(index === Math.min(list.columns - 1, last))
                    bottomLeftRadius: corner(index === last - last % list.columns)
                    bottomRightRadius: corner(index === last)
                    Behavior on topLeftRadius { Move { ease: Ease.corners } }
                    Behavior on topRightRadius { Move { ease: Ease.corners } }
                    Behavior on bottomLeftRadius { Move { ease: Ease.corners } }
                    Behavior on bottomRightRadius { Move { ease: Ease.corners } }
                    color: asks ? Colors.error_container : on ? Colors.primary_container : Colors.surface_container_highest
                    Behavior on color { ColorAnimation { duration: Ease.fade } }
                    Accessible.role: Accessible.ListItem
                    Accessible.name: r.title + (asks ? ", " + r.sure : r.note ? ", " + r.note : "")

                    Rectangle { anchors.fill: parent; topLeftRadius: tile.topLeftRadius; topRightRadius: tile.topRightRadius; bottomLeftRadius: tile.bottomLeftRadius; bottomRightRadius: tile.bottomRightRadius; color: tile.ink; opacity: hit.pressed ? 0.12 : hit.containsMouse ? 0.08 : 0 }
                    Rectangle { anchors.fill: parent; topLeftRadius: tile.topLeftRadius; topRightRadius: tile.topRightRadius; bottomLeftRadius: tile.bottomLeftRadius; bottomRightRadius: tile.bottomRightRadius; visible: tile.focused; color: "transparent"; border.width: 3; border.color: Colors.secondary }
                    MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { list.at = -1; list.press(tile.r) } }

                    // ── a window ──
                    Loader {
                        active: !!tile.r.window
                        x: 10; y: 10
                        width: parent.width - 20
                        height: 118
                        sourceComponent: Item {
                            id: pane
                            ScreencopyView {
                                id: shot
                                // (whole, and no bigger than it is)
                                readonly property real ratio: sourceSize.height > 0 ? sourceSize.width / sourceSize.height : 16 / 9
                                anchors.centerIn: parent
                                readonly property real wide: Math.min(parent.width, parent.height * ratio)
                                // (drawn big and shrunk in one go, or small letters turn to grit)
                                width: Math.max(wide, Math.min(900, sourceSize.width))
                                height: width / ratio
                                scale: wide / width
                                layer.enabled: true
                                layer.smooth: true
                                layer.mipmap: true
                                visible: hasContent
                                live: Items.open
                                captureSource: tile.r.window || null
                            }
                            Image { id: face; anchors.centerIn: parent; width: 48; height: 48; visible: !shot.hasContent && status === Image.Ready; source: tile.r.image || ""; sourceSize: Qt.size(96, 96); asynchronous: true }
                            SymbolIcon { anchors.centerIn: parent; visible: !shot.hasContent && !face.visible; text: tile.r.icon || ""; size: 44; filled: true; color: tile.ink }
                        }
                    }
                    Row {
                        visible: !!tile.r.window
                        x: 12
                        y: 136
                        height: parent.height - y - 10
                        spacing: 8
                        Image { id: badge; anchors.verticalCenter: parent.verticalCenter; width: visible ? 22 : 0; height: 22; visible: status === Image.Ready; source: tile.r.window ? tile.r.image || "" : ""; sourceSize: Qt.size(44, 44); asynchronous: true }
                        SmoothText { id: title; anchors.verticalCenter: parent.verticalCenter; width: tile.width - 24 - (badge.visible ? 30 : 0); elide: Text.ElideRight; wrapMode: Text.Wrap; maximumLineCount: 4; textFormat: Text.PlainText; text: tile.r.window ? tile.r.title : ""; font.pixelSize: 12; font.weight: 700; color: tile.ink }
                    }
                    SmallButton {
                        id: bye
                        visible: !!tile.r.more && (hit.containsMouse || hovered || tile.focused)
                        anchors { right: parent.right; top: parent.top; margins: 6 }
                        size: 36
                        filled: true
                        icon: tile.r.more ? tile.r.more.icon : ""
                        label: tile.r.more ? tile.r.more.label : ""
                        onClicked: list.more(tile.r)
                    }

                    // ── a symbol and its name ──
                    Column {
                        id: words
                        visible: !tile.r.window
                        x: 4
                        y: 12 + 32 + 8
                        width: parent.width - 8
                        spacing: 1
                        SmoothText { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: tile.r.window ? "" : tile.asks ? "Sure?" : tile.r.say || tile.r.title || ""; font.pixelSize: 13; font.weight: 800; color: tile.ink }
                        SmoothText { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; textFormat: Text.PlainText; visible: text !== "" && !(tile.r.apps && tile.r.apps.length); text: tile.r.window || tile.asks ? "" : tile.r.note || ""; font.pixelSize: 11; font.weight: 600; opacity: 0.8; color: tile.ink }
                        // what's on a workspace
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 3
                            visible: !!tile.r.apps && tile.r.apps.length > 0
                            Repeater {
                                model: tile.r.apps || []
                                Item {
                                    required property string modelData
                                    width: 18; height: 18
                                    Image { id: small; anchors.fill: parent; source: parent.modelData; sourceSize: Qt.size(36, 36); asynchronous: true }
                                    SymbolIcon { anchors.centerIn: parent; visible: small.status !== Image.Ready; text: "web_asset"; size: 16; filled: true; color: tile.ink }
                                }
                            }
                        }
                    }
                    SymbolIcon {
                        visible: !tile.r.window
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 12
                        text: tile.asks ? "priority_high" : tile.r.icon || ""
                        size: 32
                        filled: true
                        color: tile.asks ? Colors.error : tile.on ? Colors.primary : tile.ink
                    }
                }
            }
        }
    }
}
