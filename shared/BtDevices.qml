import QtQuick
import Quickshell.Bluetooth

// Bluetooth's devices and what picking one does, for every Bluetooth list (the Settings app's
// page, Puffy's control centre): your devices (connected first), and while looking, new ones
// to pair. Looking stops when the list goes (it costs the radio).
QtObject {
    id: bt
    property bool active: true          // a list is showing
    property string query: ""

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool on: !!adapter && adapter.enabled
    readonly property bool looking: on && adapter.discovering
    readonly property var devices: {
        if (!on) return []
        const q = query.trim().toLowerCase()
        return adapter.devices.values.filter(d => !q || (d.name || "").toLowerCase().indexOf(q) >= 0)
    }
    readonly property var mine: devices.filter(d => d.paired || d.connected).sort((a, b) => (b.connected - a.connected) || (a.name || "").localeCompare(b.name || ""))
    readonly property var found: devices.filter(d => !d.paired && !d.connected && d.name)

    function status(d) {
        if (d.pairing) return "Pairing…"
        if (d.state === BluetoothDeviceState.Connecting) return "Connecting…"
        if (d.state === BluetoothDeviceState.Disconnecting) return "Disconnecting…"
        if (d.connected) return "Connected" + (d.batteryAvailable ? "   ·   " + Math.round(d.battery * 100) + "%" : "")
        return d.paired ? "Paired" : "Available to pair"
    }
    // BlueZ's icon name (audio-headset, input-mouse…) as a Material symbol
    function icon(d) {
        const i = d.icon || ""
        return i.indexOf("headset") >= 0 || i.indexOf("headphone") >= 0 ? "headphones"
             : i.indexOf("audio") >= 0 ? "speaker"
             : i.indexOf("keyboard") >= 0 ? "keyboard"
             : i.indexOf("mouse") >= 0 ? "mouse"
             : i.indexOf("gaming") >= 0 || i.indexOf("joystick") >= 0 ? "sports_esports"
             : i.indexOf("phone") >= 0 ? "smartphone"
             : i.indexOf("computer") >= 0 ? "computer"
             : i.indexOf("watch") >= 0 ? "watch"
             : d.connected ? "bluetooth_connected" : "bluetooth"
    }
    function use(d) {
        if (d.connected) { d.disconnect(); return }
        if (!d.paired) { adapter.pairable = true; d.pair(); return }
        d.trusted = true
        d.connect()
    }
    function look(v) { if (on) adapter.discovering = v }

    onActiveChanged: if (!active) look(false)
    Component.onDestruction: look(false)
}
