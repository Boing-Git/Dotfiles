import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../theme"
import "../.."

// The stash under the control centre's grid while editing: every tile not on it. A click puts a
// tile at the grid's end; a drag puts it where it's let go over the grid. A grid tile let go
// over the stash comes off the grid (ModuleGrid.qml does the moving).
ColumnLayout {
    id: stashRoot
    Layout.fillWidth: true
    Layout.topMargin: 16
    visible: isEditorMode
    spacing: 12

    property bool isEditorMode: false
    property var moduleGridRoot: null
    property Item grid: null

    // is a point (in the stash's own coordinates) on the stash's box
    function holds(p) { return p.x >= box.x && p.x <= box.x + box.width && p.y >= box.y && p.y <= box.y + box.height }

    RowLayout {
        Layout.fillWidth: true
        QsText {
            text: "Add tiles"
            font.family: Vars.fontFamily
            font.pixelSize: 14
            setWeight: Font.DemiBold
            color: Theme.on_surface_variant
        }
        Item { Layout.fillWidth: true }
        QsText {
            text: "Drag to move · click to resize"
            font.family: Vars.fontFamily
            font.pixelSize: 12
            color: Theme.on_surface_variant
            opacity: 0.8
        }
    }

    Squircle {
        id: box
        Layout.fillWidth: true
        Layout.preferredHeight: Math.max(64, chips.implicitHeight + 16)
        Behavior on Layout.preferredHeight { enabled: chips.placed; NumberAnimation { duration: 250; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
        radius: 16
        antialiasing: true
        // lit while a grid tile is held over it (let go: off the grid)
        color: stashRoot.moduleGridRoot && stashRoot.moduleGridRoot.overStash ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.12) : Vars.tColor(Theme.surface, Vars.componentOpacity)
        border.color: stashRoot.moduleGridRoot && stashRoot.moduleGridRoot.overStash ? Theme.error : Theme.outline_variant
        border.width: 1
        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

        QsText {
            anchors.centerIn: parent
            visible: chips.visibleChildren.length <= 1
            text: "Every tile is on the grid"
            font.family: Vars.fontFamily
            font.pixelSize: 14
            color: Theme.on_surface_variant
        }

        Flow {
            id: chips
            x: 8
            y: 8
            width: parent.width - 16
            spacing: 8
            // (only as a tile comes or goes: while the panel opens they would slide over each other)
            property bool placed: false
            Timer { id: settle; interval: 400; onTriggered: chips.placed = false }
            Connections { target: stashRoot.moduleGridRoot; function onOrderChanged() { chips.placed = stashRoot.isEditorMode; settle.restart() } }
            move: Transition { enabled: chips.placed; NumberAnimation { properties: "x,y"; duration: 250; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

            Repeater {
                model: stashRoot.moduleGridRoot ? stashRoot.moduleGridRoot.allModules : []
                delegate: Item {
                    id: chip
                    required property string modelData
                    readonly property var g: stashRoot.moduleGridRoot
                    readonly property bool dragged: g.dragId === modelData
                    visible: !g.isOn(modelData)
                    // the add and module symbols, the name, and the end's padding
                    width: 64 + label.implicitWidth + 16
                    height: 40
                    z: dragged ? 100 : 1

                    Squircle {
                        id: face
                        width: parent.width
                        height: parent.height
                        radius: height / 2
                        antialiasing: true
                        color: Theme.part(chip.dragged ? Theme.surface_container_highest : Theme.surface_container_high)
                        scale: chip.dragged ? 1.05 : 1
                        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                        Behavior on x { enabled: !chip.dragged; NumberAnimation { duration: 250; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                        Behavior on y { enabled: !chip.dragged; NumberAnimation { duration: 250; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

                        Squircle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: Theme.on_surface
                            opacity: area.pressed ? 0.10 : area.containsMouse ? 0.08 : 0
                            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                        }
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            x: 12
                            spacing: 8
                            SymbolIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "add"
                                size: 18
                                color: Theme.primary
                            }
                            SymbolIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                text: chip.g.iconOf(chip.modelData)
                                size: 18
                                color: Theme.on_surface_variant
                            }
                        }
                        QsText {
                            id: label
                            anchors.verticalCenter: parent.verticalCenter
                            x: 64
                            text: chip.g.titleOf(chip.modelData)
                            font.family: Vars.fontFamily
                            font.pixelSize: 14
                            setWeight: 600
                            color: Theme.on_surface
                        }

                        MouseArea {
                            id: area
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: chip.dragged ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                            preventStealing: true
                            property point grab
                            property point down
                            onPressed: mouse => { grab = Qt.point(mouse.x, mouse.y); down = mapToItem(chip, mouse.x, mouse.y) }
                            onPositionChanged: mouse => {
                                const p = mapToItem(chip, mouse.x, mouse.y)
                                if (!chip.dragged) {
                                    if (!pressed || Math.hypot(p.x - down.x, p.y - down.y) < 6) return
                                    chip.g.dragId = chip.modelData
                                }
                                face.x = p.x - grab.x
                                face.y = p.y - grab.y
                            }
                            onReleased: mouse => {
                                if (!chip.dragged) return
                                const p = mapToItem(stashRoot.grid, mouse.x, mouse.y)
                                chip.g.dragId = ""
                                face.x = 0
                                face.y = 0
                                const i = chip.g.indexAt(p.x, p.y)
                                if (i >= 0) chip.g.activateModule(chip.modelData, i)
                            }
                            onCanceled: { chip.g.dragId = ""; face.x = 0; face.y = 0 }
                            onClicked: if (!chip.dragged) chip.g.activateModule(chip.modelData)
                        }
                    }
                }
            }
        }
    }
}
