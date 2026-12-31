import QtQuick
import "pictures.js" as P

// A choice you can see: one tile per option with a small drawing of it (pictures.js) over its name. Pointed at, what
// moves in it slides in from where it comes from. Unpicked: surface container highest, 12 px corners; picked:
// secondary container, 20 px, with a primary edge. They go on to the next line where the row is too narrow.
//   kind, options, labels as SettingsList's; current: the picked option; look: a number that shows in the drawings
Item {
    id: group
    property string kind: ""
    property var options: []
    property var labels: []
    property var current
    property var look
    property bool dimmed: false
    signal picked(var value)
    implicitHeight: tiles.implicitHeight

    Flow {
        id: tiles
        // (the nine places on a widget stand as they lie on it)
        width: Math.min(parent.width, group.kind === "anchor" ? 3 * 96 + 2 * spacing : parent.width)
        spacing: 8

        Repeater {
            model: group.options
            Item {
                id: b
                required property var modelData
                required property int index
                readonly property bool on: group.current === modelData
                readonly property string name: group.labels && group.labels[index] !== undefined ? group.labels[index] : String(modelData)
                readonly property var pic: P.draw(group.kind, modelData, group.look) || ({})
                readonly property color ink: b.on ? Colors.on_secondary_container : Colors.on_surface_variant
                width: 96
                height: 92
                activeFocusOnTab: visible
                function pick() { Sounds.play("tap"); group.picked(modelData) }
                Keys.onReturnPressed: pick()
                Keys.onEnterPressed: pick()
                Keys.onSpacePressed: pick()
                Accessible.role: Accessible.RadioButton
                Accessible.name: b.name
                Accessible.onPressAction: pick()
                Accessible.checkable: true
                Accessible.checked: b.on
                FocusRing { corner: tile.radius }

                Rectangle {
                    id: tile
                    anchors.fill: parent
                    radius: hit.pressed ? Look.cornerSmall : b.on ? Look.cornerLargeIncreased : Look.cornerMedium
                    color: Qt.tint(b.on ? Colors.secondary_container : Colors.surface_container_highest,
                                   Look.alpha(b.ink, hit.pressed ? Look.pressed : b.activeFocus ? Look.focus : hit.containsMouse ? Look.hover : 0))
                    border.width: b.on ? 2 : 0
                    border.color: group.dimmed ? Colors.outline : Colors.primary
                    Behavior on radius { NumberAnimation { duration: Look.spatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial.bezier } }
                    Behavior on color { ColorAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
                }

                SettingPicture { id: drawing; x: 16; y: 14; pic: b.pic; on: b.on }
                Txt {
                    x: 6
                    width: parent.width - 12
                    y: 64
                    role: "labelMedium"
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: b.name
                    color: b.ink
                }
                MouseArea {
                    id: hit
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: drawing.play()
                    onClicked: b.pick()
                }
            }
        }
    }
}
