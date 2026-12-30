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

    // the devices and what a click does (shared/BtDevices.qml, as Puffy's control centre)
    BtDevices { id: bt; query: page.query }
    readonly property var adapter: bt.adapter
    readonly property bool on: bt.on

    // (BlueZ answers a moment after the page opens)
    Timer { id: settled; interval: 2000; running: true }
    ListRow {
        icon: page.on ? "bluetooth" : "bluetooth_disabled"
        label: "Bluetooth"
        help: !page.adapter ? (settled.running ? "" : "No Bluetooth adapter") : page.on ? "" : "Off"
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
        visible: page.on && bt.mine.length === 0
        Layout.leftMargin: 16
        role: "bodyMedium"
        text: "None paired yet"
        color: Colors.on_surface_variant
    }
    Repeater {
        model: ScriptModel { values: bt.mine }
        ListRow {
            required property var modelData
            icon: bt.icon(modelData)
            iconFilled: modelData.connected
            label: modelData.name || "Unknown device"
            help: bt.status(modelData)
            picked: modelData.connected
            clickable: true
            onClicked: bt.use(modelData)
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
        model: ScriptModel { values: bt.found }
        ListRow {
            required property var modelData
            icon: bt.icon(modelData)
            label: modelData.name || "Unknown device"
            help: bt.status(modelData)
            clickable: !modelData.pairing
            onClicked: bt.use(modelData)
            Button { text: "Pair"; variant: "tonal"; size: "xs"; visible: !modelData.pairing; onClicked: bt.use(modelData) }
        }
    }
}
