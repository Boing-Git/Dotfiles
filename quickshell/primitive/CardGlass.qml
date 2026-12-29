import QtQuick
import ".."

// Dial-E's liquid glass under a shared card (About.qml, PolkitDialog.qml): over its whole window, `over` being the
// window with the `card` and how `dim` it makes the screen. `on` while there is glass (the card then leaves its colour out).
Item {
    id: root
    required property var over
    readonly property var card: over.card
    readonly property bool on: pane.active
    LiquidBackdrop { id: pictures; area: Qt.rect(root.card.x, root.card.y, root.card.width, root.card.height) }
    LiquidGlass {
        id: pane
        x: root.card.x - shadowReach
        y: root.card.y - shadowReach
        width: root.card.width + shadowReach * 2
        height: root.card.height + shadowReach * 2
        scale: root.card.scale
        opacity: root.card.opacity
        shape: "box"
        boxWidth: root.card.width
        boxHeight: root.card.height
        radius: root.card.radius
        backdrop: pictures
        tint: Prefs.liquidBody(Roles.surface_container, "popup")
        under: Qt.rgba(0, 0, 0, root.over.dim)
    }
}
