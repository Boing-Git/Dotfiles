import QtQuick
import Quickshell.Networking

// Wi-Fi's networks and what picking one does, for every Wi-Fi list (the Settings app's page,
// Puffy's control centre): the connected one first, then the saved ones, then by signal; a
// click connects, two disconnect, or asks for the password of a secured network not saved yet.
QtObject {
    id: wifi
    property bool active: true          // a list is showing: look for networks
    property string query: ""
    property string asking: ""          // the network a password is being typed for
    property string failedNet: ""       // the last one that didn't connect
    property string leaving: ""         // the connected one, clicked once: a second click disconnects it
    property Timer stay: Timer { interval: 4000; onTriggered: wifi.leaving = "" }
    // joining one can end without an answer (out of range, no address): it's called off after half a minute
    property var trying: null
    property Timer giveUp: Timer {
        interval: 30000
        onTriggered: { const n = wifi.trying; wifi.trying = null; if (n && !n.connected) wifi.failedNet = n.name }
    }

    readonly property var device: Networking.devices.values.find(d => d.type === DeviceType.Wifi) || null
    readonly property bool on: Networking.wifiEnabled
    readonly property var current: device ? device.networks.values.find(n => n.connected) || null : null
    readonly property bool scanning: !!device && device.scannerEnabled
    // the list keeps its order while it's open, so nothing moves under the pointer: each network's place is
    // what it was worth when it was first seen
    property var _worth: ({})
    onActiveChanged: { _worth = ({}); leaving = "" }
    function worth(n) {
        const id = n.name || ""
        if (!(id in _worth)) _worth[id] = (n.connected ? 200 : 0) + (n.known ? 100 : 0) + level(n)
        return _worth[id]
    }
    readonly property var networks: {
        if (!device || !on) return []
        const q = query.trim().toLowerCase()
        return device.networks.values.filter(n => !q || (n.name || "").toLowerCase().indexOf(q) >= 0)
            .sort((a, b) => worth(b) - worth(a))
    }
    property Binding scan: Binding {
        target: wifi.device; property: "scannerEnabled"; value: true
        when: wifi.active && !!wifi.device && wifi.on
    }

    // 0..1 (Quickshell's scale; a 0..100 reading is taken as a percentage)
    function level(n) { const s = n ? n.signalStrength || 0 : 0; return s > 1 ? s / 100 : s }
    function signalIcon(n) {
        const l = level(n)
        return l >= 0.75 ? "signal_wifi_4_bar" : "network_wifi_" + (l >= 0.5 ? 3 : l >= 0.25 ? 2 : 1) + "_bar"
    }
    function secured(n) { return n.security !== WifiSecurityType.Open }
    function status(n) {
        if (n.state === ConnectionState.Disconnecting) return "Disconnecting…"
        if (n.connected) return leaving === n.name ? "Click again to disconnect" : "Connected"
        if (failedNet === n.name) return "Couldn't connect"
        if (n.state === ConnectionState.Connecting) return "Connecting…"
        return n.known ? "Saved" : secured(n) ? "Secured" : "Open"
    }
    function pick(n) {
        failedNet = ""
        if (n.connected) {
            if (leaving === n.name) { leaving = ""; n.disconnect() }
            else { leaving = n.name; stay.restart() }
        } else if (n.known || !secured(n)) { trying = n; giveUp.restart(); n.connect() }
        else asking = asking === n.name ? "" : n.name
    }
    function join(n, psk) { if (!psk) return; failedNet = ""; asking = ""; trying = n; giveUp.restart(); n.connectWithPsk(psk) }
    // a network's connectionFailed: a wrong or missing password asks for it again
    function failed(n, reason) {
        failedNet = n.name
        if (reason === ConnectionFailReason.NoSecrets || reason === ConnectionFailReason.WifiAuthTimeout || reason === ConnectionFailReason.WifiClientFailed)
            asking = n.name
    }

    Component.onCompleted: {
        console.assert(signalIcon({ signalStrength: 0.9 }) === "signal_wifi_4_bar", "wifi: strong")
        console.assert(signalIcon({ signalStrength: 0.1 }) === "network_wifi_1_bar", "wifi: weak")
        console.assert(signalIcon({ signalStrength: 60 }) === "network_wifi_3_bar", "wifi: percent")
    }
}
