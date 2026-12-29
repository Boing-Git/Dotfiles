import QtQuick
import Quickshell

// A panel's list, in M3E's segmented way: big corners round the whole, small ones between the rows, and
// the picked row a pill. The mouse picks a row; the keys step in (`enter`), walk it and press.
Item {
    id: list

    property var rows: []
    property var none: ({ icon: "", text: "" })
    // the row the keys are on (-1: they're on the bar)
    property int at: -1
    // a row that asks before it does it: pressed once
    property string sure: ""
    signal done(bool goes)
    // the keys are wanted back (a password was given, or left)
    signal keysBack()

    readonly property var byKey: { const o = {}; for (const r of rows) o[r.key] = r; return o }
    // the rows change under the keys (one more notification, a network getting stronger): they stay on the
    // row they were on, and when that one's gone, where it was
    property string atKey: ""
    onAtChanged: atKey = at >= 0 && at < rows.length ? rows[at].key : ""
    onRowsChanged: {
        if (at < 0) return
        const i = rows.findIndex(r => r.key === atKey)
        at = i >= 0 ? i : Math.min(at, rows.length - 1)
        atKey = at >= 0 ? rows[at].key : ""
    }

    function enter() { if (rows.length === 0) return false; at = Math.max(0, rows.findIndex(r => r.on)); view.positionViewAtIndex(at, ListView.Contain); return true }
    function leave() { at = -1; sure = "" }
    function step(d) {
        const n = Math.max(0, Math.min(rows.length - 1, at + d))
        if (n === at) { view.nudge(d); return }
        at = n
        sure = ""
        Sounds.tick()
        view.positionViewAtIndex(at, ListView.Contain)
    }
    function press(r) {
        if (!r || r.ask) return
        if (r.sure && sure !== r.key) { sure = r.key; unsure.restart(); Sounds.play("tap"); return }
        sure = ""
        Sounds.play(r.sound || "tap")
        r.act()
        done(!!r.go)
    }
    function more(r) {
        if (!r || !r.more) return
        const k = r.key + "/more"
        if (r.more.sure && sure !== k) { sure = k; unsure.restart(); Sounds.play("tap"); return }
        sure = ""
        Sounds.play("away")
        r.more.act()
    }
    Timer { id: unsure; interval: 4000; onTriggered: list.sure = "" }

    // ── nothing in it ──
    Column {
        anchors.centerIn: parent
        width: parent.width - 40
        spacing: 10
        visible: opacity > 0
        opacity: list.rows.length === 0 ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Ease.fade } }
        SymbolIcon { anchors.horizontalCenter: parent.horizontalCenter; text: list.none.icon; size: 44; filled: true; color: Colors.on_surface_variant }
        SmoothText { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: list.none.text; font.pixelSize: 14; font.weight: 600; color: Colors.on_surface_variant }
    }

    ListView {
        id: view
        anchors.fill: parent
        clip: true
        spacing: 2
        boundsBehavior: Flickable.DragAndOvershootBounds
        // (the rows by their keys: a network that gets stronger stays the same row, and isn't made again)
        model: ScriptModel { values: list.rows.map(r => r.key) }
        function nudge(d) { bounce.stop(); bounce.from = -d * 8; bounce.start() }
        property real pushed: 0
        transform: Translate { y: view.pushed }
        NumberAnimation { id: bounce; target: view; property: "pushed"; to: 0; duration: Ease.control.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Ease.control.bezier }
        add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Ease.fade } }
        displaced: Transition { NumberAnimation { property: "y"; duration: Ease.resize.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Ease.resize.bezier } NumberAnimation { property: "opacity"; to: 1; duration: Ease.fade } }

        delegate: Rectangle {
            id: row
            required property string modelData
            required property int index
            readonly property var r: list.byKey[modelData] || ({ key: "", title: "" })
            readonly property bool on: !!r.on
            readonly property bool asks: list.sure === r.key
            readonly property bool asksMore: list.sure === r.key + "/more"
            readonly property bool focused: list.at === index
            readonly property color ink: asks || asksMore ? Colors.on_error_container : on ? Colors.ink(Colors.on_primary_container, Colors.primary_container) : Colors.on_surface
            // concentric with the panel: its 36 px corner less the 12 px round the list
            readonly property real far: 24
            width: ListView.view.width
            height: 56
            readonly property bool pill: on || hit.pressed || asks || asksMore
            topLeftRadius: pill ? 28 : index === 0 ? far : 4
            topRightRadius: topLeftRadius
            bottomLeftRadius: pill ? 28 : index === list.rows.length - 1 ? far : 4
            bottomRightRadius: bottomLeftRadius
            Behavior on topLeftRadius { Move { ease: Ease.corners } }
            Behavior on bottomLeftRadius { Move { ease: Ease.corners } }
            color: asks || asksMore ? Colors.error_container : on ? Colors.primary_container : Colors.surface_container_highest
            Behavior on color { ColorAnimation { duration: Ease.fade } }
            Accessible.role: Accessible.ListItem
            Accessible.name: r.title + (r.note ? ", " + r.note : "")

            Rectangle {
                anchors.fill: parent
                topLeftRadius: row.topLeftRadius; topRightRadius: row.topRightRadius; bottomLeftRadius: row.bottomLeftRadius; bottomRightRadius: row.bottomRightRadius
                color: hit.pressed || hit.containsMouse ? row.ink : "transparent"
                opacity: hit.pressed ? 0.12 : 0.08
            }
            // where the keys are
            Rectangle {
                anchors.fill: parent
                visible: row.focused
                topLeftRadius: row.topLeftRadius; topRightRadius: row.topRightRadius; bottomLeftRadius: row.bottomLeftRadius; bottomRightRadius: row.bottomRightRadius
                color: "transparent"
                border.width: 3
                border.color: Colors.secondary
            }
            MouseArea {
                id: hit
                anchors.fill: parent
                hoverEnabled: true
                enabled: !row.r.ask
                cursorShape: Qt.PointingHandCursor
                onClicked: { list.at = -1; list.press(row.r) }
            }

            Item {
                id: badge
                x: 12
                width: 36; height: 36
                anchors.verticalCenter: parent.verticalCenter
                Rectangle { anchors.fill: parent; radius: 18; visible: !face.visible; color: row.asks || row.asksMore ? Colors.error : row.on ? Colors.primary : Colors.secondary_container; Behavior on color { ColorAnimation { duration: Ease.fade } } }
                SymbolIcon {
                    anchors.centerIn: parent
                    visible: !face.visible
                    text: row.asks || row.asksMore ? "priority_high" : row.r.icon || ""
                    size: 22
                    filled: true
                    color: row.asks || row.asksMore ? Colors.on_error : row.on ? Colors.on_primary : Colors.on_secondary_container
                }
                Image { id: face; anchors.fill: parent; anchors.margins: row.r.picture ? 0 : 2; visible: status === Image.Ready && !row.asks; source: row.r.image || ""; asynchronous: true; sourceSize: Qt.size(72, 72); fillMode: row.r.picture ? Image.PreserveAspectFit : Image.PreserveAspectFit }
            }
            Column {
                visible: !row.r.ask
                anchors.left: badge.right
                anchors.leftMargin: 12
                anchors.right: end.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                SmoothText { width: parent.width; elide: Text.ElideRight; maximumLineCount: 1; textFormat: Text.PlainText; text: row.r.title || ""; font.pixelSize: 14; font.weight: 700; color: row.ink }
                SmoothText { width: parent.width; elide: Text.ElideRight; maximumLineCount: 1; textFormat: Text.PlainText; visible: text !== ""; text: row.asks ? row.r.sure || "" : row.asksMore ? row.r.more.sure || "" : row.r.note || ""; font.pixelSize: 12; font.weight: 500; opacity: 0.8; color: row.ink }
            }
            // a password for it: in the row itself, where its name was
            Loader {
                active: !!row.r.ask
                anchors.left: badge.right
                anchors.leftMargin: 12
                anchors.right: end.left
                anchors.rightMargin: 8
                height: parent.height
                sourceComponent: TextInput {
                    id: secret
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: TextInput.Password
                    font.family: Shared.textFont
                    font.pixelSize: 16
                    color: row.ink
                    selectionColor: Colors.primary
                    selectedTextColor: Colors.on_primary
                    clip: true
                    Component.onCompleted: forceActiveFocus()
                    Component.onDestruction: list.keysBack()
                    onAccepted: if (text.length >= 8) row.r.give(text)
                    Keys.onEscapePressed: row.r.giveUp()
                    SmoothText {
                        visible: secret.text === ""
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        elide: Text.ElideRight
                        text: (row.r.note === "Wrong password, try again" ? "Wrong password. " : "") + "Password for " + row.r.title
                        font.pixelSize: 14; font.weight: 600
                        color: Colors.on_surface_variant
                    }
                }
            }
            SmallButton {
                id: end
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                width: visible ? size : 4
                visible: !!row.r.more && !row.asks && (hit.containsMouse || hovered || row.focused || row.asksMore) || !!row.r.ask
                icon: row.r.ask ? "close" : row.asksMore ? "check" : row.r.more ? row.r.more.icon : ""
                label: row.r.ask ? "Not now" : row.r.more ? row.r.more.label : ""
                ink: row.ink
                onClicked: row.r.ask ? row.r.giveUp() : list.more(row.r)
            }
        }
    }
}
