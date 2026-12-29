import QtQuick
import "curves.js" as C

// Dial-E's own example: one of its corner dials, drawn the way Dial-E draws one: a quarter
// disc out of the corner, a band of tiles round it with the picked tile in the middle of the
// sweep, a knob inside. It moves on Dial-E's springs as edited here: the disc opens on
// expressive default spatial, the ring turns on expressive fast spatial, a tile switches its
// colour on expressive fast effects, and turning past either end shakes on shake. The spring
// being edited takes over every move of its kind, and play() shows it.
Item {
    id: scene
    clip: true

    property var values: ({})      // Dial-E's springs as edited: { id: { stiffness, dampingRatio } }
    property string picked: ""     // the one being edited
    readonly property string hint: "Click the dial to open or close it  ·  scroll on it to turn the ring  ·  click a tile to switch it"

    readonly property string kind: picked === "shake" ? "shake" : /Effects$/.test(picked) ? "effects" : "spatial"
    // the spring a move runs on: the one being edited when it's of the move's kind
    function springFor(id, k) { return kind === k && values[picked] ? values[picked] : values[id] || null }

    // a control center's tiles, and which are on
    readonly property var icons: ["wifi", "bluetooth", "dark_mode", "volume_up", "brightness_6", "notifications", "airplanemode_active", "battery_full", "settings"]
    readonly property var startsOn: [true, false, true, true, false, true, false, false, false]
    property int notch: 3

    // ── measures ── the dial's corner is the scene's bottom left
    readonly property real openR: Math.max(90, Math.min(height - 12, width * 0.7))
    readonly property real closedR: 26
    readonly property real r: closedR + (openR - closedR) * opening.value
    readonly property real step: 24        // degrees from one tile to the next
    readonly property real bandR: r * 0.7
    readonly property real tileR: Math.max(5, r * 0.105)
    // the band and its tiles come in once the disc is a quarter open
    readonly property real shown: Math.max(0, Math.min(1, (opening.value - 0.25) / 0.5))

    Mover { id: opening; spring: scene.springFor("expressiveDefaultSpatial", "spatial"); to: 1 }
    Mover { id: turn; spring: scene.springFor("expressiveFastSpatial", "spatial"); to: scene.notch }
    Mover { id: shaking; spring: scene.springFor("shake", "shake"); epsilon: 0.01 }

    function play() {
        if (kind === "effects") tiles.itemAt(notch).flip()
        else if (kind === "shake") shake(1)
        else { opening.to = 1; opening.snap(0) }
    }
    // a knob pulled past its end: kicked the way it was pulled, ringing out round where it rests
    function shake(dir) { if (shaking.spring) shaking.kick(dir * C.kickFor(7, shaking.spring)) }
    function turnBy(d) {
        const n = notch + d
        if (n < 0 || n >= icons.length) shake(-d)
        else notch = n
    }
    function mix(a, b, t) {
        t = Math.max(0, Math.min(1, t))
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1)
    }
    Component.onCompleted: { opening.snap(1); turn.snap(notch) }

    // the disc
    Rectangle {
        width: scene.r * 2
        height: width
        radius: width / 2
        x: -scene.r
        y: scene.height - scene.r
        color: Colors.surface_container_lowest
    }
    // the band the tiles ride on
    Rectangle {
        readonly property real thick: scene.tileR * 2.9
        width: (scene.bandR + thick / 2) * 2
        height: width
        radius: width / 2
        x: -width / 2
        y: scene.height - height / 2
        color: "transparent"
        border.width: thick
        border.color: Colors.surface_container_high
        opacity: scene.shown
    }
    Repeater {
        id: tiles
        model: scene.icons.length
        Item {
            id: tile
            required property int index
            property bool isOn: scene.startsOn[index]
            function flip() { isOn = !isOn }
            Mover { id: lit; spring: scene.springFor("expressiveFastEffects", "effects"); to: tile.isOn ? 1 : 0 }
            Component.onCompleted: lit.snap(lit.to)

            readonly property real deg: 45 + (index - turn.value) * scene.step + shaking.value
            // 1 in the middle of the sweep (the picked tile), 0 a tile away
            readonly property real middle: Math.max(0, 1 - Math.abs(deg - 45) / scene.step)
            readonly property real size: scene.tileR * 2 * (0.8 + 0.34 * middle)
            x: scene.bandR * Math.cos(deg * Math.PI / 180) - size / 2
            y: scene.height - scene.bandR * Math.sin(deg * Math.PI / 180) - size / 2
            width: size
            height: size
            // fade out over the sweep's edges rather than cut off there
            opacity: scene.shown * Math.max(0, Math.min(1, (deg + 10) / 14)) * Math.max(0, Math.min(1, (100 - deg) / 14))
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: scene.mix(Colors.secondary_container, Colors.primary, lit.value)
            }
            SymbolIcon {
                anchors.centerIn: parent
                text: scene.icons[tile.index]
                size: tile.size * 0.52
                filled: lit.value > 0.5
                color: scene.mix(Colors.on_secondary_container, Colors.on_primary, lit.value)
            }
        }
    }
    // the knob: the picked tile's icon
    Rectangle {
        readonly property real kr: scene.r * 0.36
        width: kr * 2
        height: width
        radius: kr
        x: -kr
        y: scene.height - kr
        color: Colors.surface_container_high
        SymbolIcon {
            x: parent.kr + parent.kr * 0.42 - width / 2
            y: parent.kr - parent.kr * 0.42 - height / 2
            text: scene.icons[scene.notch]
            size: Math.max(8, parent.kr * 0.42)
            filled: true
            color: Colors.primary
            opacity: scene.shown
        }
    }

    MouseArea {
        anchors.fill: parent
        property real wheelSum: 0
        cursorShape: Math.hypot(mouseX, scene.height - mouseY) <= scene.r ? Qt.PointingHandCursor : Qt.ArrowCursor
        hoverEnabled: true
        onClicked: mouse => {
            if (Math.hypot(mouse.x, scene.height - mouse.y) > scene.r) return
            for (let i = 0; i < tiles.count; i++) {
                const t = tiles.itemAt(i)
                if (t.opacity > 0.4 && Math.hypot(mouse.x - t.x - t.width / 2, mouse.y - t.y - t.height / 2) <= t.width / 2 + 2) { t.flip(); return }
            }
            opening.to = opening.to > 0.5 ? 0 : 1
        }
        // a notch per wheel step (120), however finely a touchpad sends it
        onWheel: wheel => {
            if (opening.to < 0.5) return
            wheelSum += wheel.angleDelta.y
            while (Math.abs(wheelSum) >= 120) {
                scene.turnBy(wheelSum < 0 ? 1 : -1)
                wheelSum -= wheelSum < 0 ? -120 : 120
            }
        }
    }
}
