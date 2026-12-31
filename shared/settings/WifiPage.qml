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
    note: "NetworkManager's networks. Click one to connect; click the connected one twice to disconnect."

    // the networks, their order and what a click does (shared/WifiNets.qml, as Puffy's control centre)
    WifiNets { id: wifi; query: page.query }
    property string revealing: ""   // the saved network whose password sudo is asked for
    property string shownNet: ""
    property string shownSecret: ""


    ListRow {
        icon: Networking.wifiEnabled ? "wifi" : "wifi_off"
        label: "Wi-Fi"
        help: !wifi.device ? "No Wi-Fi adapter" : !Networking.wifiEnabled ? "Off" : wifi.current ? "Connected to " + wifi.current.name : wifi.networks.length ? "Not connected" : "Looking for networks…"
        clickable: !!wifi.device       // (no adapter: nothing to switch)
        onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
        Toggle { enabled: !!wifi.device; checked: Networking.wifiEnabled && enabled; onToggled: v => Networking.wifiEnabled = v }
    }

    Heading { visible: Networking.wifiEnabled && !!wifi.device; text: "Networks" }
    Txt {
        visible: Networking.wifiEnabled && !!wifi.device && wifi.networks.length === 0
        Layout.leftMargin: 16
        role: "bodyMedium"
        text: wifi.device && page.query ? "No network matches “" + page.query + "”" : "None found yet"
        color: Colors.on_surface_variant
    }
    Repeater {
        model: ScriptModel { values: wifi.networks }
        ListRow {
            id: net
            required property var modelData
            readonly property var n: modelData
            icon: wifi.signalIcon(n)
            iconFilled: n.connected
            label: n.name || "Hidden network"
            help: wifi.status(n) + (page.shownNet === n.name ? "   ·   Password: " + page.shownSecret : "")
            helpColor: wifi.failedNet === n.name ? Colors.error : Colors.on_surface_variant
            picked: n.connected
            clickable: true
            onClicked: wifi.pick(n)
            Connections {
                target: net.n
                function onConnectionFailed(reason) { wifi.failed(net.n, reason) }
            }
            IconButton {
                visible: net.n.known
                icon: page.shownNet === net.n.name ? "visibility_off" : "key"
                tip: page.shownNet === net.n.name ? "Hide the password" : "Show the password"
                onClicked: {
                    if (page.shownNet === net.n.name) { page.shownNet = ""; page.shownSecret = ""; return }
                    auth.wrong = false
                    page.revealing = page.revealing === net.n.name ? "" : net.n.name
                }
            }
            IconButton { visible: net.n.known; icon: "delete"; tip: "Forget it"; onClicked: { if (page.shownNet === net.n.name) page.shownNet = ""; net.n.forget() } }
            under: [
                // its password, typed: Enter connects
                RowLayout {
                    visible: wifi.asking === net.n.name
                    Layout.fillWidth: true
                    spacing: 8
                    TextField {
                        id: psk
                        Layout.fillWidth: true
                        label: "Password"
                        echoMode: TextInput.Password
                        onSubmitted: t => { if (t) { wifi.join(net.n, t); psk.clear() } }
                    }
                    Button { text: "Connect"; onClicked: psk.submitted(psk.typed) }
                },
                // sudo first, then its saved password is read back (nmcli -s)
                RowLayout {
                    visible: page.revealing === net.n.name
                    Layout.fillWidth: true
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
            ]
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

            // (-e no: else a : or \ in the password comes with a \ before it)
            secret.command = ["nmcli", "-s", "-e", "no", "-g", "802-11-wireless-security.psk", "connection", "show", "id", ssid]
            secret.running = true
        }
    }
    Process {
        id: secret
        stdout: StdioCollector { onStreamFinished: { page.shownNet = auth.ssid; page.shownSecret = text.trim() || "(none saved)" } }
    }
}
