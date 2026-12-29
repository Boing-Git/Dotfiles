import QtQuick
import QtQuick.Shapes

// Spotlight's own example: its three pieces, moving on its springs as edited here. A click on the
// search field sends them off and calls them back, a click on the second turns the field into a list
// and back, a click on the third goes to the next type. Play shows the value being edited.
Item {
    id: scene
    clip: true

    property var values: ({})      // Spotlight's motion as edited: springs { stiffness, dampingRatio }, leave [x1, y1, x2, y2], times in ms
    property string picked: ""     // the one being edited
    readonly property string hint: "Click the field to send it off  ·  the second piece for a list  ·  the third for the next type"
    function sp(id) { return values[id] || null }
    function ms(id, other) { return typeof values[id] === "number" ? values[id] : other }

    property bool here: true
    property bool list: false
    property bool pressed: false
    property bool on: false
    property int type: 0
    readonly property var types: [["App", "apps", 9, 0.07], ["Setting", "tune", 6, 0.1], ["Control", "bolt", 12, 0.06], ["Wallpaper", "image", 4, 0.14]]

    function play() {
        if (picked === "resize") list = !list
        else if (picked === "corners") { pressed = true; letGo.restart() }
        else if (picked === "roll" || picked === "cookie") type = (type + 1) % 4
        else if (picked === "control" || picked === "fade") on = !on
        else if (picked === "shake") shaker.kick(12 * Math.sqrt(sp("shake") ? sp("shake").stiffness : 1400))
        else if (here) { here = false; back.restart() }
        else here = true
    }
    Timer { id: letGo; interval: 380; onTriggered: scene.pressed = false }
    Timer { id: back; interval: scene.ms("leaveTime", 440) + 2 * scene.ms("stagger", 70) + 260; onTriggered: scene.here = true }

    Mover { id: shaker; spring: scene.sp("shake"); epsilon: 0.05 }
    Mover { id: grown; spring: scene.sp("resize"); epsilon: 0.001; to: scene.list ? 1 : 0; Component.onCompleted: snap(to) }
    Mover { id: soft; spring: scene.sp("corners"); epsilon: 0.001; to: scene.pressed ? 1 : 0; Component.onCompleted: snap(to) }
    Mover { id: turned; spring: scene.sp("roll"); epsilon: 0.001; to: scene.type; Component.onCompleted: snap(to) }
    Mover { id: knob; spring: scene.sp("control"); epsilon: 0.001; to: scene.on ? 1 : 0; Component.onCompleted: snap(to) }

    // a piece: 0 in its place, 1 out of the scene below, turned; it comes on the spring and goes on the curve
    component Piece: Item {
        id: piece
        property int slot: 0
        property color color: Colors.primary_container
        property var radii: [8, 8, 8, 8]
        property int way: -1
        default property alias content: inside.data
        transform: [
            Rotation { origin.x: piece.width / 2; origin.y: piece.height / 2; angle: piece.go * 30 * piece.way },
            Translate { y: piece.go * (scene.height * 1.1 - piece.y) }
        ]
        // (one number for both ways: whichever moved last)
        property real go: 0
        Mover { id: arrive; spring: scene.sp("arrive"); epsilon: 0.0005; to: 0; onValueChanged: if (scene.here) piece.go = value }
        Mover { id: leave; bezier: scene.values.leave || null; duration: scene.ms("leaveTime", 440); to: 0; onValueChanged: if (!scene.here) piece.go = value }
        Timer {
            id: wait
            onTriggered: {
                if (scene.here) { piece.way = -1; arrive.snap(1) }
                else { piece.way = 1; leave.to = 0; leave.snap(0); leave.to = 1 }
            }
        }
        Connections {
            target: scene
            function onHereChanged() { wait.interval = Math.max(1, (scene.here ? piece.slot : 2 - piece.slot) * scene.ms("stagger", 70)); wait.restart() }
        }
        Rectangle {
            anchors.fill: parent
            color: piece.color
            topLeftRadius: piece.radii[0]; topRightRadius: piece.radii[1]; bottomRightRadius: piece.radii[2]; bottomLeftRadius: piece.radii[3]
            Behavior on color { ColorAnimation { duration: scene.ms("fade", 160); easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
        }
        Item { id: inside; anchors.fill: parent }
    }

    // the cookie behind the third piece's word, rolling from one type's shape into the next
    component Wave: Shape {
        id: wave
        property color color: "transparent"
        function radii(k) { const [, , n, a] = scene.types[k], out = []; for (let i = 0; i < 72; i++) out.push((1 + a * Math.cos(n * i / 72 * 2 * Math.PI)) / (1 + a)); return out }
        property int from: scene.type
        property int at: scene.type
        Mover { id: morph; spring: scene.sp("cookie"); epsilon: 0.002; to: 1; Component.onCompleted: snap(1) }
        Connections { target: scene; function onTypeChanged() { wave.from = wave.at; wave.at = scene.type; morph.snap(0) } }
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillColor: wave.color
            PathPolyline {
                path: {
                    const a = wave.radii(wave.from), b = wave.radii(wave.at), t = morph.value, r = wave.width / 2, out = []
                    for (let i = 0; i <= 72; i++) { const k = i % 72, g = k / 72 * 2 * Math.PI, d = r * (a[k] + (b[k] - a[k]) * t); out.push(Qt.point(r + d * Math.cos(g), r + d * Math.sin(g))) }
                    return out
                }
            }
        }
    }

    Item {
        id: stage
        readonly property real high: Math.min(64, scene.height * 0.32)
        readonly property real big: high / 2
        width: Math.min(400, scene.width - 40)
        x: (scene.width - width) / 2 + shaker.value
        y: scene.height * 0.2
        readonly property real side: high * (1.08 - 0.12 * Math.max(0, grown.value))
        readonly property real tight: 8 + (20 - 8) * soft.value

        Piece {
            id: field
            slot: 0
            width: stage.width - 2 * (stage.side + 2)
            height: stage.high + (scene.height * 0.62 - stage.high) * grown.value
            color: scene.on ? Colors.primary_container : Colors.surface_container
            radii: [stage.big, 8, scene.list ? 20 : 8, stage.big]
            SymbolIcon { x: 20; y: (stage.high - height) / 2; text: scene.list ? "wifi" : "search"; size: 20; color: scene.on ? Colors.on_primary_container : Colors.on_surface_variant }
            Txt { x: 50; y: (stage.high - height) / 2; role: "bodyLarge"; text: scene.list ? "Wi-Fi" : "Search"; color: scene.on ? Colors.on_primary_container : Colors.on_surface_variant }
            Rectangle {
                id: track
                visible: field.width > 190
                anchors.right: parent.right; anchors.rightMargin: 16
                y: (stage.high - height) / 2
                width: 44; height: 26; radius: 13
                color: scene.on ? Colors.primary : Colors.surface_container_highest
                border.width: scene.on ? 0 : 2
                border.color: Colors.outline
                Behavior on color { ColorAnimation { duration: scene.ms("fade", 160); easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
                Rectangle { readonly property real d: 12 + 6 * knob.value; width: d; height: d; radius: d / 2; x: 13 - d / 2 + 18 * knob.value; anchors.verticalCenter: parent.verticalCenter; color: scene.on ? Colors.on_primary : Colors.outline }
                MouseArea { anchors.fill: parent; z: 2; cursorShape: Qt.PointingHandCursor; onClicked: scene.on = !scene.on }
            }
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    x: 10; y: stage.high + index * 30
                    width: field.width - 20; height: 28
                    visible: y + height < field.height - 4
                    radius: index === 0 ? 14 : 4
                    color: index === 0 ? Colors.primary_container : Colors.surface_container_highest
                }
            }
            MouseArea { anchors.fill: parent; z: -1; cursorShape: Qt.PointingHandCursor; onClicked: { scene.here = false; back.restart() } }
        }
        Piece {
            slot: 1
            x: field.width + 2
            width: stage.side; height: stage.high
            color: Colors.primary_container
            radii: [stage.tight, stage.tight, stage.tight, stage.tight]
            clip: true
            Repeater {
                model: 4
                SymbolIcon {
                    required property int index
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: (stage.high - height) / 2 + (index - turned.value) * stage.high
                    visible: Math.abs(index - turned.value) < 0.98
                    text: scene.types[index][1]; filled: true; size: 26
                    color: Colors.on_primary_container
                }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onPressed: scene.pressed = true; onReleased: scene.pressed = false; onCanceled: scene.pressed = false; onClicked: scene.list = !scene.list }
        }
        Piece {
            slot: 2
            x: field.width + stage.side + 4
            width: stage.side; height: stage.high
            color: [Colors.tertiary_container, Colors.secondary_container, Colors.tertiary, Colors.primary][scene.type]
            radii: [8, stage.big, stage.big, 8]
            readonly property color ink: [Colors.on_tertiary_container, Colors.on_secondary_container, Colors.on_tertiary, Colors.on_primary][scene.type]
            Wave { anchors.centerIn: parent; width: stage.high - 10; height: width; color: parent.parent.ink; opacity: 0.16 }
            Column {
                anchors.centerIn: parent
                SymbolIcon { anchors.horizontalCenter: parent.horizontalCenter; text: scene.types[scene.type][1]; filled: true; size: 20; color: parent.parent.parent.ink }
                Txt { role: "labelMedium"; text: scene.types[scene.type][0]; color: parent.parent.parent.ink }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: scene.type = (scene.type + 1) % 4 }
        }
    }
}
