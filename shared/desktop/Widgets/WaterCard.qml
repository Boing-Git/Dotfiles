import QtQuick
import Quickshell
import "../.."
import "../../theme"
import "../../core/primitives" as Primitives
import "cards.js" as Sums

// The glasses of water you drank today, out of the day's goal (Settings), and this week's days.
// daemons/DesktopNotes.qml keeps the counts.
DesktopCard {
    id: root
    widget: "Water"
    key: "Water"
    width: 360
    height: 184
    SystemClock { id: clock; precision: SystemClock.Hours }
    readonly property int goal: Math.max(1, Vars.desktopWaterGoal)
    readonly property int count: DesktopNotes.water[Sums.day(clock.date)] || 0

    // the glass fills up
    Primitives.Squircle {
        id: glass
        x: 16; y: 16
        width: 72
        height: parent.height - 32
        radius: Math.max(0, root.corner - 16)
        color: Theme.part(Theme.surface_container_highest, false, true)
        Primitives.Squircle {
            id: level
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: Math.max(root.count > 0 ? 2 * parent.radius : 0, parent.height * Math.min(1, root.count / root.goal))
            Behavior on height { enabled: !Vars.reduceMotion; NumberAnimation { duration: 500; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
            radius: parent.radius
            color: Theme.primary
        }
        // the one just drunk falls in
        SymbolIcon { id: drop; anchors.horizontalCenter: parent.horizontalCenter; opacity: 0; text: "water_drop"; filled: true; size: 22; color: Theme.primary }
        ParallelAnimation {
            id: fall
            NumberAnimation { target: drop; property: "y"; from: 4; to: Math.max(4, glass.height - level.height - 14); duration: 280; easing.type: Easing.InQuad }
            SequentialAnimation {
                PropertyAction { target: drop; property: "opacity"; value: 1 }
                PauseAnimation { duration: 230 }
                NumberAnimation { target: drop; property: "opacity"; to: 0; duration: 80; easing.type: Easing.InOutSine }
            }
        }
        SymbolIcon { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 12 } text: root.count >= root.goal ? "check" : "water_drop"; filled: true; size: 24; color: root.count > 0 ? Theme.on_primary : Theme.on_surface_variant; Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } } }
    }
    DesktopCard.Big { id: number; x: 108; y: 8; text: root.count }
    DesktopCard.Line { anchors { left: number.right; leftMargin: 8; baseline: number.baseline } text: "/ " + root.goal + (root.goal === 1 ? " glass" : " glasses") }

    // the week
    Row {
        x: 108
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        spacing: 4
        Repeater {
            model: Sums.week(clock.date)
            Column {
                required property var modelData
                spacing: 4
                Rectangle {
                    width: 14; height: 32; radius: 7
                    color: Theme.part(Theme.surface_container_highest, false, true)
                    Rectangle {
                        readonly property real full: Math.min(1, (DesktopNotes.water[modelData.key] || 0) / root.goal)
                        anchors.bottom: parent.bottom
                        width: 14; radius: 7
                        height: full > 0 ? Math.max(14, 32 * full) : 0
                        Behavior on height { enabled: !Vars.reduceMotion; NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
                        color: modelData.today ? Theme.primary : Theme.secondary
                    }
                }
                DesktopCard.Label { width: 14; horizontalAlignment: Text.AlignHCenter; text: modelData.letter; color: modelData.today ? Theme.primary : Theme.on_surface_variant }
            }
        }
    }
    Row {
        anchors { right: parent.right; bottom: parent.bottom; margins: 16 }
        spacing: 4
        DesktopCard.Press { icon: "remove"; says: "One glass less"; enabled: root.count > 0; onUsed: DesktopNotes.drink(-1) }
        DesktopCard.Press { icon: "add"; main: true; says: "One glass more"; onUsed: { DesktopNotes.drink(1); if (!Vars.reduceMotion && root.count < root.goal) fall.restart() } }
    }
}
