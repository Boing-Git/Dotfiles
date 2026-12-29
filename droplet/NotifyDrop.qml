import Quickshell
import Quickshell.Wayland
import QtQuick
import "dial-e" as DialE

// A notification arriving: a drop comes out of Droplet's edge, three quarters of the way along
// it (the OSD has the middle; on the top edge the AI does), hanging from it on a strand of
// liquid, the app's icon in it, and a card beside it: the app, the title, the text and its own
// buttons (Reply, Snooze…). A click opens it (its own action), a right-click lets it go; left alone it goes back into the edge
// after `hold` (not while the mouse is on it) and waits in Control center → Notifications.
// Do not disturb (Settings) keeps them in, except an urgent one. The server is Dial-E's
// (Notifs.qml, through the dial-e link: one server, whichever shell runs).
PanelWindow {
    id: pop

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "droplet-notify"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    visible: drop !== null
    // only the drop and its card take the mouse
    mask: Region { item: card; Region { item: dropHit } }

    // ── settings ── px and ms
    // the drop: its radius and how far its middle comes out; the liquid behind the edge; the
    // card's width and its gap from the drop; how long it stays; where along the edge (a share)
    readonly property real dropR: 30
    readonly property real dropOut: 104
    readonly property real edgeR: 52
    readonly property real cardWidth: 340
    readonly property real cardGap: 14
    readonly property int hold: 6000
    readonly property real along: 0.74

    readonly property real sw: screen ? screen.width : width
    readonly property real sh: screen ? screen.height : height

    // ── the edge ── (Settings → Edge) the point `d` px out from it, `along` of the way
    readonly property string side: Settings.edge
    readonly property bool across: side === "top" || side === "bottom"
    function point(d) {
        const a = (across ? sw : sh) * along
        return side === "right" ? Qt.point(sw - d, a) : side === "left" ? Qt.point(d, a)
            : side === "top" ? Qt.point(a, d) : Qt.point(a, sh - d)
    }
    // the way into the screen
    readonly property real inX: side === "right" ? -1 : side === "left" ? 1 : 0
    readonly property real inY: side === "bottom" ? -1 : side === "top" ? 1 : 0

    // ── what is out ── the notification, what to show for it, and its drop
    property var shown: null
    property var info: ({})
    property Item drop: null

    Connections {
        target: DialE.Notifs
        function onArrived(n) { pop.arrive(n) }
    }
    // let go somewhere else (the list, the app): it goes too
    Connections {
        target: pop.shown
        ignoreUnknownSignals: true
        function onClosed() { pop.goAway() }
    }

    function arrive(n) {
        const i = DialE.Notifs.info(n)
        if (Settings.dnd && !i.urgent) return
        shown = n
        info = i
        const hidden = point(-(dropR + 6)), at = point(dropOut)
        const node = { label: "", icon: i.symbol || "notifications", image: i.image, leaf: false }
        if (drop && drop.role !== "gone") drop.node = node
        else {
            drop = dropC.createObject(layer, { node: node, r: dropR, role: "seed", toX: hidden.x, toY: hidden.y, homeX: at.x, homeY: at.y })
            drop.toX = at.x
            drop.toY = at.y
        }
        DialE.Notifs.chime(n)
        holdTimer.restart()
    }
    function goAway() {
        holdTimer.stop()
        shown = null
        const hidden = point(-(dropR + 6))
        if (drop && drop.role !== "gone") drop.leaveInto(hidden.x, hidden.y)
        goneTimer.restart()
    }
    Timer {
        id: holdTimer
        interval: pop.hold
        onTriggered: if (over.hovered || dropArea.containsMouse) restart(); else pop.goAway()
    }
    Timer {
        id: goneTimer
        interval: 700
        onTriggered: if (!pop.shown) pop.drop = null
    }
    function use(button) {
        const n = shown
        if (!n) return
        Sounds.play(button === Qt.RightButton ? "away" : "tap")
        if (drop) drop.flash()
        if (button === Qt.RightButton) DialE.Notifs.dismiss(n)
        else DialE.Notifs.open(n)
        goAway()
    }

    // the glass it's all made of, in the Liquid Glass design (Glass.qml)
    Glass { id: pane; anchors.fill: parent; awake: pop.visible }

    // (its place here when it isn't glass: a shape that comes back from the glass is put last, over everything)
    Item { id: strand; anchors.fill: parent }

    // the strand of liquid from behind the edge to the drop (under it)
    Goo {
        parent: pane.on ? pane.shapes : strand
        z: pane.on ? -1 : 0
        anchors.fill: parent
        visible: !!pop.drop
        readonly property point body: pop.point(-pop.edgeR)
        ax: body.x
        ay: body.y
        ar: pop.edgeR
        bodyA: true
        bx: pop.drop ? pop.drop.cx : body.x
        by: pop.drop ? pop.drop.cy : body.y
        br: pop.drop ? pop.drop.reach(ax, ay) * pop.drop.size : 0
        color: pop.drop ? pop.drop.paint : "transparent"
        spread: 0.7
        thread: 8
    }
    Item { id: layer; anchors.fill: parent; readonly property Item glass: pane }
    Component { id: dropC; Bubble {} }

    Item {
        id: dropHit
        readonly property point at: pop.point(pop.dropOut)
        width: pop.shown ? pop.dropR * 2 + 12 : 0
        height: width
        x: at.x - width / 2
        y: at.y - height / 2
        MouseArea {
            id: dropArea
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => pop.use(mouse.button)
        }
    }

    GlassBox { of: card; glass: pane }
    // the card: beside the drop, further into the screen; it grows out of the drop
    Rectangle {
        id: card
        readonly property point at: pop.point(pop.dropOut)
        readonly property real reach: pop.dropR + pop.cardGap + (pop.across ? height : width) / 2
        width: pop.cardWidth
        height: words.implicitHeight + 28 + (buttons.count > 0 ? buttonRow.implicitHeight + 10 : 0)
        x: at.x + pop.inX * reach - width / 2
        y: at.y + pop.inY * reach - height / 2
        radius: 28                  // M3E extra large
        color: pane.on ? "transparent" : Colors.surface_container
        visible: scale > 0.02
        // what it says comes once the card has first reached its size, and is gone before the card is
        property bool landed: false
        onScaleChanged: if (scale > 0.99) landed = true; else if (scale < 0.1) landed = false
        scale: pop.shown || words.opacity > 0.02 ? 1 : 0
        // (it fades with the spring it grows on, so the two never part)
        opacity: Math.max(0, Math.min(1, scale * 1.6))
        transformOrigin: pop.side === "right" ? Item.Right : pop.side === "left" ? Item.Left : pop.side === "top" ? Item.Top : Item.Bottom
        Behavior on scale { SpringAnimation { spring: 4.5; damping: Shared.reduceMotion ? 0.5 : 0.3; epsilon: 0.005 } }

        // (the card's buttons take the hover from its click)
        HoverHandler { id: over }

        // the state layer: the whole card is the button
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Colors.on_surface
            opacity: cardArea.pressed ? 0.1 : cardArea.containsMouse ? 0.08 : 0
            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
        }

        Column {
            id: words
            x: 18
            y: 14
            opacity: pop.shown && card.landed ? 1 : 0
            ContentFade on opacity {}
            width: parent.width - 36
            spacing: 3
            SmoothText {
                width: parent.width
                text: pop.info.app || ""
                elide: Text.ElideRight
                font.pixelSize: 12
                font.weight: 600
                color: Colors.on_surface_variant
            }
            SmoothText {
                width: parent.width
                text: pop.info.summary || ""
                visible: text !== ""
                elide: Text.ElideRight
                font.pixelSize: 14
                font.weight: 700
                color: Colors.on_surface
            }
            SmoothText {
                width: parent.width
                text: pop.info.body || ""
                visible: text !== ""
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                font.pixelSize: 12
                color: Colors.on_surface_variant
            }
        }
        MouseArea {
            id: cardArea
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => pop.use(mouse.button)
        }

        // its own buttons: M3's tonal ones, over the card's click
        Flow {
            id: buttonRow
            x: 14
            y: words.y + words.implicitHeight + 10
            width: parent.width - 28
            spacing: 8
            opacity: words.opacity
            Repeater {
                id: buttons
                model: DialE.Notifs.buttons(pop.shown)
                Rectangle {
                    id: button
                    required property var modelData
                    width: Math.min(buttonRow.width, says.implicitWidth + 32)
                    height: 36
                    radius: 18
                    color: Colors.secondary_container
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.text
                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: Colors.on_secondary_container
                        opacity: hit.pressed ? 0.1 : hit.containsMouse ? 0.08 : 0
                    }
                    SmoothText {
                        id: says
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, button.width - 32)
                        text: button.modelData.text
                        elide: Text.ElideRight
                        font.pixelSize: 14
                        font.weight: 600
                        color: Colors.on_secondary_container
                    }
                    MouseArea {
                        id: hit
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { Sounds.play("tap"); if (pop.drop) pop.drop.flash(); button.modelData.press(); pop.goAway() }
                    }
                }
            }
        }
    }
}
