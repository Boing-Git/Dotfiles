import QtQuick
import Quickshell
import "../.."
import "../../theme"
import "../../core/primitives" as Primitives

// A to-do list: a click ticks one off (another brings it back), the ticked ones go when the list is cleared.
// daemons/DesktopNotes.qml keeps it; adding one is typed in the desktop's menu, which can take the keys.
DesktopCard {
    id: root
    widget: "To-do list"
    key: "Todo"
    width: 256
    height: 284
    readonly property var items: DesktopNotes.todo
    // (told apart by their words, and the second "milk" by being the second: a row that stays is the same row, so it can move)
    readonly property var rows: { const n = {}; return items.map((t, i) => { n[t.text] = (n[t.text] || 0) + 1; return { key: t.text + "\n" + n[t.text], text: t.text, done: t.done, at: i } }) }
    readonly property int done: items.filter(i => i.done).length

    DesktopCard.Title { x: 20; y: 24; text: "To do" }
    DesktopCard.Label { anchors { right: add.left; rightMargin: 8; verticalCenter: add.verticalCenter } visible: root.items.length > 0; text: root.done + " / " + root.items.length }
    DesktopCard.Press { id: add; anchors { right: parent.right; top: parent.top; margins: 14 } icon: "add"; main: true; says: "Add something to do"; onUsed: root.ask("todo") }

    DesktopCard.Line {
        anchors.centerIn: parent
        opacity: root.items.length === 0 ? 1 : 0
        ContentFade on opacity { after: 150 }
        text: "Nothing to do"
        color: Theme.on_surface_variant
    }
    ListView {
        id: list
        anchors { fill: parent; leftMargin: 12; rightMargin: 12; topMargin: 64; bottomMargin: root.done > 0 ? 60 : 12 }
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel { objectProp: "key"; values: root.rows }
        // a new one grows in, a cleared one slides out, and the rest close up
        add: Transition { NumberAnimation { properties: "opacity,scale"; from: 0; to: 1; duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
        remove: Transition { ParallelAnimation {
            NumberAnimation { property: "opacity"; to: 0; duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard }
            NumberAnimation { property: "x"; to: 48; duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandardAccelerate }
        } }
        displaced: Transition { ParallelAnimation {
            NumberAnimation { property: "y"; duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard }
            NumberAnimation { properties: "opacity,scale"; to: 1; duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard }     // (one still growing in)
        } }
        delegate: Primitives.Squircle {
            id: row
            required property var modelData
            width: ListView.view.width
            height: Math.max(40, words.height + 16)
            radius: 12
            color: Qt.alpha(Theme.on_surface, area.pressed ? 0.1 : area.containsMouse ? 0.08 : 0)
            Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
            Accessible.role: Accessible.CheckBox
            Accessible.name: modelData.text
            Accessible.checked: modelData.done
            SymbolIcon { x: 8; anchors.verticalCenter: parent.verticalCenter; text: row.modelData.done ? "check_circle" : "radio_button_unchecked"; filled: row.modelData.done; size: 22; color: row.modelData.done ? Theme.primary : Theme.on_surface_variant; Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } } }
            Primitives.QsText {
                id: words
                x: 40
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 48
                text: row.modelData.text
                font.pixelSize: 14
                setWeight: 600
                font.strikeout: row.modelData.done
                color: row.modelData.done ? Theme.on_surface_variant : Theme.on_surface
                Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
            MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sounds.play(row.modelData.done ? "off" : "on"); DesktopNotes.tick(row.modelData.at) } }
        }
    }
    DesktopCard.Press { anchors { right: parent.right; bottom: parent.bottom; margins: 12 } visible: opacity > 0; opacity: root.done > 0 ? 1 : 0; text: "Clear the done"; onUsed: DesktopNotes.clear() }
}
