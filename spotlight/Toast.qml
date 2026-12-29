import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "dial-e" as DialE

// A notification arriving: the bar's three pieces again, down from the top edge. What it says, the app's picture on
// its cookie (or the whole picture it brought), and a piece that sends it away. A click on it opens it, a right-click or the last piece lets it go;
// left alone it goes back up after a while and waits in Notifications. Do not disturb keeps them in, except an
// urgent one, which stays until you've seen to it. The server is Dial-E's (one server, whichever shell runs).
PanelWindow {
    id: pop

    anchors { top: true; left: true; right: true }
    implicitHeight: Math.max(260, row.height + 100)
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "spotlight-notify"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    visible: !a.gone || !b.gone || !c.gone
    mask: Region { x: row.x; y: pop.out ? row.y : 0; width: pop.out ? row.width : 0; height: pop.out ? row.height : 0 }

    readonly property int hold: 6000

    property var shown: null
    property var info: ({})
    property bool out: false

    Connections { target: DialE.Notifs; function onArrived(n) { pop.arrive(n) } }
    // let go somewhere else (the list, the app): it goes too
    Connections { target: pop.shown; ignoreUnknownSignals: true; function onClosed() { pop.away() } }

    function arrive(n) {
        const i = DialE.Notifs.info(n)
        if (Shared.dnd && !i.urgent) return
        // (one is showing already: the pieces take the new one with a nudge)
        if (out) nudge.restart()
        shown = n
        info = Object.assign({}, i, { image: Items.photoOf(n) || i.image })
        out = true
        DialE.Notifs.chime(n)
        hide.restart()
    }
    function away() { out = false; hide.stop(); shown = null }
    Timer { id: hide; interval: pop.hold; onTriggered: if (over.hovered || pop.info.urgent) restart(); else pop.away() }
    function open() { const n = shown; if (!n) return; Sounds.play("tap"); DialE.Notifs.open(n); away() }
    function dismiss() { const n = shown; if (!n) return; Sounds.play("away"); DialE.Notifs.dismiss(n); away() }

    Item {
        id: row
        // as wide as its words, up to a line that's easy to read, then as high; a picture it brought is whole
        readonly property real says: Math.round(Math.max(240, Math.min(400, pop.width - 260, Math.max(title.implicitWidth, more.implicitWidth, from.implicitWidth) + 44)))
        readonly property real ratio: icon.status === Image.Ready && icon.implicitHeight > 0 ? icon.implicitWidth / icon.implicitHeight : 1
        readonly property bool photo: Math.abs(ratio - 1) > 0.12
        width: a.width + b.width + c.width + 4
        height: Math.max(80, words.implicitHeight + 28, photo ? 112 : 0)
        x: (pop.width - width) / 2
        y: 24
        transform: Translate { id: shift }
        NumberAnimation { id: nudge; target: shift; property: "y"; from: Ease.calm ? 0 : 10; to: 0; duration: Ease.control.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Ease.control.bezier }
        HoverHandler { id: over }

        Piece {
            id: a
            slot: 0; here: pop.out; away: -(row.height + 80)
            width: row.says; height: row.height
            radii: [32, 10, 10, 32]
            color: said.pressed ? Colors.surface_container_highest : Colors.surface_container_high
            Column {
                id: words
                x: 24
                width: parent.width - 40
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                SmoothText { id: from; width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: pop.info.app || ""; font.pixelSize: 12; font.weight: 600; color: pop.info.urgent ? Colors.error : Colors.on_surface_variant }
                SmoothText { id: title; width: parent.width; elide: Text.ElideRight; wrapMode: Text.Wrap; maximumLineCount: 3; textFormat: Text.PlainText; visible: text !== ""; text: pop.info.summary || ""; font.pixelSize: 15; font.weight: 800; color: Colors.on_surface }
                SmoothText { id: more; width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; wrapMode: Text.Wrap; maximumLineCount: 8; visible: text !== ""; text: pop.info.body || ""; font.pixelSize: 13; font.weight: 500; color: Colors.on_surface_variant }
            }
            MouseArea { id: said; anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor; onClicked: m => m.button === Qt.RightButton ? pop.dismiss() : pop.open() }
        }
        Piece {
            id: b
            slot: 1; here: pop.out; away: -(row.height + 80)
            x: a.width + 2; width: row.photo ? Math.round(Math.min(220, row.height * row.ratio)) : 80; height: row.height
            radii: face.pressed ? [26, 26, 26, 26] : [10, 10, 10, 10]
            color: Colors.primary_container
            Cookie { visible: !row.photo; anchors.centerIn: parent; width: 56; height: 56; kind: "App"; color: pop.info.urgent ? Colors.error : Colors.primary; turning: pop.out }
            ClippingRectangle {
                anchors.centerIn: parent
                width: row.photo ? parent.width : 34; height: row.photo ? parent.height : 34
                radius: row.photo ? b.tile.topLeftRadius : 0
                color: "transparent"
                Image { id: icon; anchors.fill: parent; source: pop.info.image || ""; sourceSize: Qt.size(440, 440); mipmap: true; fillMode: Image.PreserveAspectFit; asynchronous: true; visible: status === Image.Ready }
            }
            SymbolIcon { anchors.centerIn: parent; visible: !icon.visible; text: pop.info.symbol || "notifications"; size: 28; filled: true; color: pop.info.urgent ? Colors.on_error : Colors.on_primary }
            MouseArea { id: face; anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor; onClicked: m => m.button === Qt.RightButton ? pop.dismiss() : pop.open() }
        }
        Piece {
            id: c
            slot: 2; here: pop.out; away: -(row.height + 80)
            x: a.width + b.width + 4; width: 68; height: row.height
            radii: bye.pressed ? [26, 26, 26, 26] : [10, 32, 32, 10]
            color: Colors.tertiary_container
            SymbolIcon { anchors.centerIn: parent; anchors.horizontalCenterOffset: -2; text: "close"; size: 24; weight: 600; color: Colors.ink(Colors.on_tertiary_container, Colors.tertiary_container) }
            MouseArea { id: bye; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pop.dismiss() }
        }
    }
}
