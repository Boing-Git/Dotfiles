import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth

// Bluetooth (Puffy's page, in the app's look): on / off, visible to others, your devices
// (connect, disconnect, forget) and, while looking, new ones to pair.
Page {
    id: page
    property string query: ""
    note: "BlueZ's adapter and devices. Click a device to connect it, or to disconnect it."

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool on: !!adapter && adapter.enabled
    readonly property var devices: {
        if (!on) return []
        const q = query.trim().toLowerCase()
        return adapter.devices.values.filter(d => !q || (d.name || "").toLowerCase().indexOf(q) >= 0)
    }
    readonly property var mine: devices.filter(d => d.paired || d.connected).sort((a, b) => b.connected - a.connected)
    readonly property var found: devices.filter(d => !d.paired && !d.connected)

    function status(d) {
        if (d.pairing) return "Pairing…"
        if (d.state === BluetoothDeviceState.Connecting) return "Connecting…"
        if (d.state === BluetoothDeviceState.Disconnecting) return "Disconnecting…"
        if (d.connected) return "Connected" + (d.batteryAvailable ? "   ·   " + Math.round(d.battery * 100) + "%" : "")
        return d.paired ? "Paired" : "Available to pair"
    }
    function use(d) {
        if (d.connected) { d.disconnect(); return }
        if (!d.paired) { adapter.pairable = true; d.pair(); return }
        d.trusted = true
        d.connect()
    }

    ListRow {
        icon: page.on ? "bluetooth" : "bluetooth_disabled"
        label: "Bluetooth"
        help: !page.adapter ? "No Bluetooth adapter" : page.on ? "" : "Off"
        clickable: !!page.adapter
        onClicked: page.adapter.enabled = !page.adapter.enabled
        Toggle { visible: !!page.adapter; checked: page.on; onToggled: v => page.adapter.enabled = v }
    }
    ListRow {
        visible: page.on
        icon: "visibility"
        label: "Visible to other devices"
        help: "So a phone or a speaker can find this computer"
        clickable: true
        onClicked: page.adapter.discoverable = !page.adapter.discoverable
        Toggle { checked: page.on && page.adapter.discoverable; onToggled: v => page.adapter.discoverable = v }
    }

    Heading { visible: page.on; text: "Your devices" }
    Txt {
        visible: page.on && page.mine.length === 0
        Layout.leftMargin: 16
        role: "bodyMedium"
        text: "None paired yet"
        color: Colors.on_surface_variant
    }
    Repeater {
        model: page.mine
        ListRow {
            required property var modelData
            icon: modelData.connected ? "bluetooth_connected" : "bluetooth"
            iconFilled: modelData.connected
            label: modelData.name || "Unknown device"
            help: page.status(modelData)
            picked: modelData.connected
            clickable: true
            onClicked: page.use(modelData)
            IconButton { icon: "delete"; tip: "Forget it"; onClicked: modelData.forget() }
        }
    }

    Heading { visible: page.on; text: "New devices" }
    ListRow {
        visible: page.on
        icon: "bluetooth_searching"
        label: page.adapter && page.adapter.discovering ? "Looking for devices…" : "Look for devices"
        help: "Put the device in pairing mode first"
        clickable: true
        onClicked: page.adapter.discovering = !page.adapter.discovering
        Toggle { checked: page.on && page.adapter.discovering; onToggled: v => page.adapter.discovering = v }
    }
    Repeater {
        model: page.found
        ListRow {
            required property var modelData
            icon: "devices_other"
            label: modelData.name || "Unknown device"
            help: page.status(modelData)
            clickable: !modelData.pairing
            onClicked: page.use(modelData)
            Button { text: "Pair"; variant: "tonal"; size: "xs"; visible: !modelData.pairing; onClicked: page.use(modelData) }
        }
    }
    // stop looking when the page goes (it costs the radio)
    Component.onDestruction: if (adapter && adapter.discovering) adapter.discovering = false
}
