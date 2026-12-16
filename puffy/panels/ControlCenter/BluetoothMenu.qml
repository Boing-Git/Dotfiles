import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../.."
import "../../core/primitives" as Primitives

// Bluetooth's page: on / off, your devices (shared/BtDevices.qml: connected first, with their
// battery), a click connects or disconnects, forget; the last row looks for new devices and
// lists them to pair. Looking stops when the page closes.
DetailPage {
    id: bluetoothMenu
    title: "Bluetooth"
    subtitle: !bt.adapter ? "No Bluetooth adapter" : !bt.on ? "Off" : bt.looking ? "Looking for devices…" : connectedCount > 0 ? connectedCount + " connected" : "Nothing connected"
    hasToggle: !!bt.adapter
    toggleOn: bt.on
    onToggled: bt.adapter.enabled = !bt.adapter.enabled
    busy: bt.looking
    emptyText: !bt.adapter ? "This computer has no Bluetooth adapter" : !bt.on ? "Turn Bluetooth on to use your devices" : ""

    readonly property int connectedCount: bt.mine.filter(d => d.connected).length

    BtDevices { id: bt; active: bluetoothMenu.isActive }

    Repeater {
        model: bt.mine
        delegate: DetailRow {
            required property var modelData
            required property int index
            isFirst: index === 0
            isLast: false
            selected: modelData.connected
            icon: bt.icon(modelData)
            title: modelData.name || "Unknown device"
            subtitle: bt.status(modelData)
            onClicked: bt.use(modelData)
            Primitives.IconButton {
                icon: "delete"
                iconColor: Theme.on_surface_variant
                onClicked: modelData.forget()
            }
        }
    }

    // looking for new devices: the one place that starts it, and where they show
    DetailRow {
        isFirst: bt.mine.length === 0
        isLast: bt.found.length === 0
        icon: bt.looking ? "bluetooth_searching" : "add"
        title: bt.looking ? "Looking for devices…" : "Pair a new device"
        subtitle: bt.looking ? "Put the device in pairing mode" : ""
        onClicked: bt.look(!bt.looking)
    }
    Repeater {
        model: bt.found
        delegate: DetailRow {
            required property var modelData
            required property int index
            isLast: index === bt.found.length - 1
            icon: bt.icon(modelData)
            title: modelData.name
            subtitle: bt.status(modelData)
            onClicked: if (!modelData.pairing) bt.use(modelData)
        }
    }
}
