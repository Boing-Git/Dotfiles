import QtQuick

// Puffy's own example: its clock pill grows into a panel the way Puffy's panels open (width
// and height on expressive spatial slow, as its power menu and control center do), the
// panel's rows come in on the emphasized curves (decelerate in, accelerate out: Puffy's fade
// curve), and a highlight moves between rows on the standard curve, every move over the base
// length. The curve being edited takes over the move it's for; one nothing here uses
// (expressive fast, standard decelerate or accelerate) moves the panel instead, and play()
// shows it.
Item {
    id: scene
    clip: true

    property var values: ({})      // Puffy's curves and lengths as edited: { id: [4] | ms }
    property string picked: ""     // the one being edited
    readonly property string hint: "Click the pill to open the panel, and again to close it  ·  click a row to move the highlight"

    readonly property real duration: typeof values.base === "number" ? values.base : 240
    function curve(id) { const v = values[id]; return v && v.length === 4 ? v : null }
    readonly property bool panelShows: ["expressiveSpatialFast", "standardDecelerate", "standardAccelerate"].indexOf(picked) >= 0
    readonly property var panelCurve: panelShows ? curve(picked) : curve("expressiveSpatialSlow")

    // it starts as the pill: the first play opens it
    property bool open: false
    property int row: 1
    readonly property var rows: [["wifi", "Wi-Fi"], ["bluetooth", "Bluetooth"], ["nightlight", "Night light"], ["do_not_disturb_on", "Do not disturb"]]

    Mover { id: grow; bezier: scene.panelCurve; duration: scene.duration; to: scene.open ? 1 : 0 }
    Mover { id: rowsIn; bezier: scene.curve(scene.open ? "emphasizedDecelerate" : "emphasizedAccelerate"); duration: scene.duration; to: scene.open ? 1 : 0 }
    Mover { id: pick; bezier: scene.curve("standard"); duration: scene.duration; to: scene.row }
    Component.onCompleted: { grow.snap(grow.to); rowsIn.snap(rowsIn.to); pick.snap(pick.to) }

    function play() {
        if (picked === "standard") { if (!open) open = true; else row = (row + 1) % rows.length; return }
        const coming = picked === "emphasizedDecelerate" || picked === "standardDecelerate"
        const going = picked === "emphasizedAccelerate" || picked === "standardAccelerate"
        // in: from the pill to the panel; out: back; anything else: the other way from now
        if (coming || going) {
            open = coming
            grow.snap(coming ? 0 : 1)
            rowsIn.snap(coming ? 0 : 1)
        } else open = !open
    }

    // ── measures: the pill at the bottom, the panel it grows into ──
    readonly property real pillW: 132
    readonly property real pillH: 44
    readonly property real panelW: Math.min(width - 36, 400)
    readonly property real panelH: Math.min(height - 28, 236)
    readonly property real g: grow.value

    Rectangle {
        id: panel
        width: scene.pillW + (scene.panelW - scene.pillW) * scene.g
        height: Math.max(8, scene.pillH + (scene.panelH - scene.pillH) * scene.g)
        x: (scene.width - width) / 2
        y: scene.height - 14 - height
        radius: Math.min(height / 2, 22 + 6 * Math.max(0, scene.g))
        color: Colors.surface_container_lowest
        clip: true

        // the clock the pill shows, gone as the rows come in
        SmoothText {
            anchors.horizontalCenter: parent.horizontalCenter
            y: (scene.pillH - height) / 2
            text: "12:30"
            color: Colors.on_surface
            font.family: Look.font
            font.pixelSize: 16
            font.weight: Font.DemiBold
            opacity: Math.max(0, 1 - rowsIn.value * 1.6)
        }

        // the rows, sliding up into place as they fade in
        Item {
            id: list
            x: 16
            width: scene.panelW - 32
            height: scene.panelH - 28
            y: 14 + (1 - rowsIn.value) * 18
            opacity: Math.max(0, Math.min(1, rowsIn.value))
            readonly property real rowH: (height - 8) / scene.rows.length
            // the highlight, moving on the standard curve
            Rectangle {
                width: list.width
                height: list.rowH - 6
                y: pick.value * list.rowH + 3
                radius: height / 2
                color: Colors.secondary_container
            }
            Repeater {
                model: scene.rows
                Item {
                    id: r
                    required property var modelData
                    required property int index
                    readonly property bool picked: Math.round(pick.to) === index
                    width: list.width
                    height: list.rowH
                    y: index * list.rowH
                    SymbolIcon {
                        x: 16
                        anchors.verticalCenter: parent.verticalCenter
                        text: r.modelData[0]
                        size: 20
                        filled: r.picked
                        color: r.picked ? Colors.on_secondary_container : Colors.on_surface_variant
                    }
                    SmoothText {
                        x: 48
                        anchors.verticalCenter: parent.verticalCenter
                        text: r.modelData[1]
                        color: r.picked ? Colors.on_secondary_container : Colors.on_surface
                        font.family: Look.font
                        font.pixelSize: 14
                        font.weight: Font.Medium
                    }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: mouseX >= panel.x && mouseX <= panel.x + panel.width && mouseY >= panel.y ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: mouse => {
            if (mouse.x < panel.x || mouse.x > panel.x + panel.width || mouse.y < panel.y) return
            const ly = mouse.y - panel.y - list.y
            if (scene.open && grow.value > 0.9 && ly >= 0 && ly < list.rowH * scene.rows.length) scene.row = Math.floor(ly / list.rowH)
            else scene.open = !scene.open
        }
    }
}
