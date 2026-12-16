import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import "../../theme"
import "../.."

// The display's page: the focused monitor's scale, one row each; the one in use is picked.
DetailPage {
    id: displayMenu
    readonly property var monitor: Hyprland.focusedMonitor
    title: "Display scale"
    subtitle: monitor ? monitor.name + "   ·   " + monitor.width + " × " + monitor.height : ""

    Repeater {
        model: [1.0, 1.25, 1.5, 2.0]
        delegate: DetailRow {
            required property var modelData
            required property int index
            readonly property bool inUse: !!displayMenu.monitor && Math.abs(displayMenu.monitor.scale - modelData) < 0.01
            isFirst: index === 0
            isLast: index === 3
            selected: inUse
            icon: "fit_screen"
            title: modelData + "×"
            subtitle: inUse ? "In use" : modelData === 1 ? "Smallest, most room" : modelData === 2 ? "Largest" : ""
            // the focused monitor only; the others keep theirs
            onClicked: Quickshell.execDetached(["hyprctl", "eval", "hl.monitor({ output = \"" + (displayMenu.monitor ? displayMenu.monitor.name : "") + "\", mode = \"preferred\", position = \"auto\", scale = " + modelData + " })"])
        }
    }
}
