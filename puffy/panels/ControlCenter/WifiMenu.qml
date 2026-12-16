import QtQuick
import QtQuick.Layouts
import Quickshell.Networking
import "../../theme"
import "../.."
import "../../core/primitives" as Primitives

// Wi-Fi's page: on / off, the networks around (shared/WifiNets.qml: connected, then saved,
// then by signal), a click connects or disconnects, a secured network not saved yet asks for
// its password right under its row, a saved one can be forgotten.
DetailPage {
    id: wifiMenu
    title: "Wi-Fi"
    subtitle: !nets.device ? "No Wi-Fi adapter" : !nets.on ? "Off" : nets.current ? "Connected to " + nets.current.name : nets.scanning ? "Looking for networks…" : "Not connected"
    hasToggle: !!nets.device
    toggleOn: nets.on
    onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
    busy: nets.on && nets.scanning && nets.networks.length === 0
    emptyText: !nets.device ? "This computer has no Wi-Fi adapter" : !nets.on ? "Turn Wi-Fi on to see the networks around you" : nets.networks.length === 0 ? "Looking for networks…" : ""

    WifiNets { id: nets; active: wifiMenu.isActive }

    Repeater {
        model: nets.networks
        delegate: ColumnLayout {
            id: net
            required property var modelData
            required property int index
            readonly property var n: modelData
            Layout.fillWidth: true
            spacing: 2

            Connections {
                target: net.n
                function onConnectionFailed(reason) { nets.failed(net.n, reason) }
            }

            DetailRow {
                isFirst: net.index === 0
                isLast: net.index === nets.networks.length - 1 && nets.asking !== net.n.name
                selected: net.n.connected
                icon: nets.signalIcon(net.n)
                title: net.n.name || "Hidden network"
                subtitle: nets.status(net.n)
                subtitleError: nets.failedNet === net.n.name
                onClicked: nets.pick(net.n)

                SymbolIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: nets.secured(net.n) && !net.n.known
                    text: "lock"
                    size: 18
                    color: Theme.on_surface_variant
                }
                Primitives.IconButton {
                    visible: net.n.known
                    icon: "delete"
                    iconColor: Theme.on_surface_variant
                    onClicked: net.n.forget()
                }
            }

            // its password, typed: Enter connects, Escape gives up
            Primitives.GroupedListItem {
                id: askRow
                visible: nets.asking === net.n.name
                Layout.fillWidth: true
                Layout.preferredHeight: 56
                isLast: net.index === nets.networks.length - 1
                onVisibleChanged: if (visible) psk.forceActiveFocus()
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 64
                    anchors.rightMargin: 8
                    spacing: 8
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 40
                        radius: 20
                        color: Vars.tColor(Theme.surface_container_highest, Vars.componentOpacity)
                        border.width: psk.activeFocus ? 2 : 0
                        border.color: Theme.primary
                        TextInput {
                            id: psk
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: TextInput.Password
                            font.family: Vars.fontFamily
                            font.pixelSize: 14
                            color: Theme.on_surface
                            selectByMouse: true
                            onAccepted: { nets.join(net.n, text); text = "" }
                            Keys.onEscapePressed: nets.asking = ""
                            QsText {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !psk.text
                                text: "Password"
                                font.family: Vars.fontFamily
                                font.pixelSize: 14
                                color: Theme.on_surface_variant
                            }
                        }
                    }
                    Primitives.IconButton {
                        icon: "arrow_forward"
                        iconColor: Theme.primary
                        onClicked: psk.accepted()
                    }
                }
            }
        }
    }
}
