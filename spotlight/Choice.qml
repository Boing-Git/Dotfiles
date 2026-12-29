import QtQuick

// A switch as big as the piece it fills: its two sides as M3E's connected buttons, each a symbol and a word (the
// sun and the moon), and the one it's on is round and takes more of the room. A click on the other goes there.
Item {
    id: choice
    // [[icon, word] when it's off, [icon, word] when it's on]
    property var sides: [["close", "Off"], ["check", "On"]]
    property bool on: false
    property real outer: 48
    property real inner: 12
    signal flipped()

    property real lean: on ? 1 : 0
    Behavior on lean { Move { ease: Ease.control } }
    Repeater {
        // (made anew for another switch's sides: a symbol that turns into another one mid-way sat low)
        model: choice.sides
        Rectangle {
            id: side
            required property int index
            required property var modelData
            readonly property bool picked: (index === 1) === choice.on
            readonly property real share: 0.42 + 0.16 * (index === 1 ? choice.lean : 1 - choice.lean)
            readonly property real wide: (choice.width - 2) * share
            readonly property color ink: picked ? Colors.on_primary : Colors.on_surface_variant
            x: index === 0 ? 0 : choice.width - wide
            width: wide
            height: choice.height
            color: picked ? Colors.primary : Colors.surface_container_high
            Behavior on color { ColorAnimation { duration: Ease.fade } }
            topLeftRadius: picked || index === 0 ? choice.outer : choice.inner
            bottomLeftRadius: topLeftRadius
            topRightRadius: picked ? choice.outer : choice.inner
            bottomRightRadius: topRightRadius
            Behavior on topLeftRadius { Move { ease: Ease.corners } }
            Behavior on topRightRadius { Move { ease: Ease.corners } }
            scale: hit.pressed && !picked ? 0.97 : 1
            Behavior on scale { Move { ease: Ease.corners } }
            Rectangle { anchors.fill: parent; topLeftRadius: side.topLeftRadius; bottomLeftRadius: side.topLeftRadius; topRightRadius: side.topRightRadius; bottomRightRadius: side.topRightRadius; color: side.ink; opacity: side.picked ? 0 : hit.pressed ? 0.12 : hit.containsMouse ? 0.08 : 0 }
            Row {
                anchors.centerIn: parent
                spacing: 10
                SymbolIcon { anchors.verticalCenter: parent.verticalCenter; text: side.modelData[0]; size: 30; filled: side.picked; color: side.ink }
                SmoothText { anchors.verticalCenter: parent.verticalCenter; text: side.modelData[1]; font.pixelSize: 18; font.weight: 800; color: side.ink }
            }
            Accessible.role: Accessible.RadioButton
            Accessible.name: side.modelData[1]
            MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: side.picked ? Qt.ArrowCursor : Qt.PointingHandCursor; onClicked: if (!side.picked) choice.flipped() }
        }
    }
}
