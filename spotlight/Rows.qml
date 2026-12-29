import QtQuick
import Quickshell

// A panel's list, in M3E's segmented way: big corners round the whole, small ones between the rows, and
// the picked row a pill. A row is as high as what it says, and a picture in it (a copied one) keeps its own shape.
Picker {
    id: list
    high: rows.length === 0 ? emptyHigh : view.contentHeight
    // the most that shows in `room`: when the list goes on, half of the next row, so you can see that it does
    function cut(room) {
        if (high <= room) return high
        let best = room
        for (let i = 0; i < view.count; i++) {
            const r = view.itemAtIndex(i)
            if (!r) break
            const mid = r.y + r.height / 2
            if (mid > room) break
            best = mid
        }
        return best
    }
    onReveal: i => view.positionViewAtIndex(i, ListView.Contain)
    onBumped: d => view.nudge(d)

    ListView {
        id: view
        anchors.fill: parent
        clip: true
        spacing: 2
        // (every row is made at once: the list knows how high it is)
        cacheBuffer: 6000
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
            height: Math.max(56, Math.ceil(says.implicitHeight) + 20, badge.height + (shot ? 16 : 20))
            // a picture (a copied one, a screenshot a notification brought): whole, in its own shape
            readonly property real own: r.photo && face.status === Image.Ready && face.implicitHeight > 0 ? face.implicitWidth / face.implicitHeight : 1
            readonly property real shot: r.ratio ? r.ratio : Math.abs(own - 1) > 0.12 ? own : 0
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
                width: row.shot ? Math.min(176, 104 * row.shot) : 36
                height: row.shot ? width / row.shot : 36
                // (beside a long text it stays at its top)
                y: row.height > 84 && !row.shot ? 12 : (row.height - height) / 2
                Rectangle { anchors.fill: parent; radius: 18; visible: !face.visible; color: row.asks || row.asksMore ? Colors.error : row.on ? Colors.primary : Colors.secondary_container; Behavior on color { ColorAnimation { duration: Ease.fade } } }
                SymbolIcon {
                    anchors.centerIn: parent
                    visible: !face.visible
                    text: row.asks || row.asksMore ? "priority_high" : row.r.icon || ""
                    size: 22
                    filled: true
                    color: row.asks || row.asksMore ? Colors.on_error : row.on ? Colors.on_primary : Colors.on_secondary_container
                }
                Image { id: face; anchors.fill: parent; anchors.margins: row.shot ? 0 : 2; visible: status === Image.Ready && !row.asks; source: row.r.image || ""; asynchronous: true; sourceSize: row.r.ratio || row.r.photo ? Qt.size(352, 352) : Qt.size(72, 72); fillMode: Image.PreserveAspectFit }
            }
            Column {
                id: says
                visible: !row.r.ask
                anchors.left: badge.right
                anchors.leftMargin: 12
                anchors.right: end.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                SmoothText { width: parent.width; elide: Text.ElideRight; wrapMode: Text.Wrap; maximumLineCount: 3; textFormat: Text.PlainText; text: row.r.title || ""; font.pixelSize: 14; font.weight: 700; color: row.ink }
                SmoothText { width: parent.width; elide: Text.ElideRight; wrapMode: Text.Wrap; maximumLineCount: 6; textFormat: Text.PlainText; visible: text !== ""; text: row.asks ? row.r.sure || "" : row.asksMore ? row.r.more.sure || "" : row.r.note || ""; font.pixelSize: 12; font.weight: 500; opacity: 0.8; color: row.ink }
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
                // (its place is kept while it's out of sight: the words don't move as the mouse comes)
                width: row.r.more || row.r.ask ? size : 4
                opacity: shows ? 1 : 0
                enabled: shows
                readonly property bool shows: !!row.r.more && !row.asks && (hit.containsMouse || hovered || row.focused || row.asksMore) || !!row.r.ask
                icon: row.r.ask ? "close" : row.asksMore ? "check" : row.r.more ? row.r.more.icon : ""
                label: row.r.ask ? "Not now" : row.r.more ? row.r.more.label : ""
                ink: row.ink
                onClicked: row.r.ask ? row.r.giveUp() : list.more(row.r)
            }
        }
    }
}
