import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Networking

// Wi-Fi (Puffy's page, in the app's look): on / off, the networks around (the connected one
// first, then the saved ones, then by signal), connect, a password for a secured network you
// haven't saved, disconnect, forget, and a saved network's password once sudo says it's you.
Page {
    id: page
    property string query: ""
    note: "NetworkManager's networks. Click one to connect (or to disconnect the connected one)."

    // the networks, their order and what a click does (shared/WifiNets.qml, as Puffy's control centre)
    WifiNets { id: wifi; query: page.query }
    property string revealing: ""   // the saved network whose password sudo is asked for
    property string shownNet: ""
    property string shownSecret: ""


    ListRow {
        icon: Networking.wifiEnabled ? "wifi" : "wifi_off"
        label: "Wi-Fi"
        help: !wifi.device ? "No Wi-Fi adapter" : Networking.wifiEnabled ? (wifi.device.scannerEnabled ? "Looking for networks…" : "") : "Off"
        clickable: true
        onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
        Toggle { checked: Networking.wifiEnabled; onToggled: v => Networking.wifiEnabled = v }
    }

    Heading { visible: Networking.wifiEnabled; text: "Networks" }
    Txt {
        visible: Networking.wifiEnabled && wifi.networks.length === 0
        Layout.leftMargin: 16
        role: "bodyMedium"
        text: page.query ? "No network matches “" + page.query + "”" : "None found yet"
        color: Colors.on_surface_variant
    }
    Repeater {
        model: wifi.networks
        ColumnLayout {
            id: net
            required property var modelData
            readonly property var n: modelData
            Layout.fillWidth: true
            spacing: 0
            Connections {
                target: net.n
                function onConnectionFailed(reason) { wifi.failed(net.n, reason) }
            }
            ListRow {
                icon: wifi.signalIcon(net.n)
                iconFilled: net.n.connected
                label: net.n.name || "Hidden network"
                help: wifi.status(net.n) + (page.shownNet === net.n.name ? "   ·   Password: " + page.shownSecret : "")
                helpColor: wifi.failedNet === net.n.name ? Colors.error : Colors.on_surface_variant
                picked: net.n.connected
                clickable: true
                onClicked: wifi.pick(net.n)
                IconButton {
                    visible: net.n.known
                    icon: page.shownNet === net.n.name ? "visibility_off" : "key"
                    tip: page.shownNet === net.n.name ? "Hide the password" : "Show the password"
                    onClicked: {
                        if (page.shownNet === net.n.name) { page.shownNet = ""; page.shownSecret = ""; return }
                        page.revealing = page.revealing === net.n.name ? "" : net.n.name
                    }
                }
                IconButton { visible: net.n.known; icon: "delete"; tip: "Forget it"; onClicked: { if (page.shownNet === net.n.name) page.shownNet = ""; net.n.forget() } }
            }
            // its password, typed: Enter connects
            RowLayout {
                visible: wifi.asking === net.n.name
                Layout.fillWidth: true
                Layout.leftMargin: 56
                Layout.rightMargin: 16
                Layout.bottomMargin: 8
                spacing: 8
                TextField {
                    id: psk
                    Layout.fillWidth: true
                    label: "Password"
                    echoMode: TextInput.Password
                    onSubmitted: t => { if (t) { wifi.join(net.n, t); psk.clear() } }
                }
                Button { text: "Connect"; onClicked: psk.submitted(psk.typed) }
            }
            // sudo first, then its saved password is read back (nmcli -s)
            RowLayout {
                visible: page.revealing === net.n.name
                Layout.fillWidth: true
                Layout.leftMargin: 56
                Layout.rightMargin: 16
                Layout.bottomMargin: 8
                spacing: 8
                TextField {
                    id: sudoPwd
                    Layout.fillWidth: true
                    label: "Your password, to show the network's"
                    supporting: auth.wrong ? "That isn't it" : ""
                    error: auth.wrong
                    echoMode: TextInput.Password
                    onSubmitted: t => { if (t) { auth.ssid = net.n.name; auth.pwd = t; auth.running = true; sudoPwd.clear() } }
                }
                Button { text: "Show"; variant: "tonal"; onClicked: sudoPwd.submitted(sudoPwd.typed) }
            }
        }
    }

    // the password goes to sudo's stdin, never onto a command line
    Process {
        id: auth
        property string pwd: ""
        property string ssid: ""
        property bool wrong: false
        command: ["sudo", "-S", "-k", "-p", "", "true"]
        stdinEnabled: true
        onStarted: { write(pwd + "\n"); pwd = "" }
        onExited: code => {
            wrong = code !== 0
            if (wrong) return
            page.revealing = ""
            secret.command = ["nmcli", "-s", "-g", "802-11-wireless-security.psk", "connection", "show", "id", ssid]
            secret.running = true
        }
    }
    Process {
        id: secret
        stdout: StdioCollector { onStreamFinished: { page.shownNet = auth.ssid; page.shownSecret = text.trim() || "(none saved)" } }
    }
}
