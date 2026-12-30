import QtQuick
import Quickshell
import Quickshell.Bluetooth
import "../.."
import "../../theme"
import "../../core/primitives" as Primitives

// How full what's connected over Bluetooth is: headphones, a mouse, a controller… (those that say).
DesktopCard {
    id: root
    widget: "Batteries"
    key: "Battery"
    width: 256
    // (never smaller than with nothing connected, so the widgets around it stay lined up)
    height: Math.max(160, 32 + list.count * 64 - 8)
    Behavior on height { enabled: !Vars.reduceMotion; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
    BtDevices { id: bt }
    readonly property var devices: bt.mine.filter(d => d.connected && d.batteryAvailable).slice(0, 5)

    Column {
        anchors.centerIn: parent
        visible: list.count === 0
        spacing: 8
        SymbolIcon { anchors.horizontalCenter: parent.horizontalCenter; text: "headphones"; size: 48; filled: true; color: Theme.primary }
        DesktopCard.Line { anchors.horizontalCenter: parent.horizontalCenter; text: bt.on ? "Nothing connected" : "Bluetooth is off"; color: Theme.on_surface_variant }
    }
    Column {
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 16 }
        spacing: 8
        Repeater {
            id: list
            model: ScriptModel { values: root.devices }
            Item {
                id: row
                required property var modelData
                readonly property real level: modelData.battery
                readonly property bool low: level <= 0.15
                width: parent.width
                height: 56
                // one just connected comes in once the card has made room
                opacity: 0
                Component.onCompleted: opacity = 1
                ContentFade on opacity { after: Vars.animationDuration }
                Primitives.Squircle {
                    width: 56; height: 56; radius: 28
                    color: row.low ? Theme.error : Theme.primary
                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                    SymbolIcon { anchors.centerIn: parent; text: bt.icon(row.modelData); size: 28; filled: true; color: row.low ? Theme.on_error : Theme.on_primary }
                }
                DesktopCard.Label { x: 68; y: 6; width: parent.width - 68; text: row.modelData.name }
                DesktopCard.Big { x: 68; y: 20; text: Math.round(row.level * 100) + "%"; font.pixelSize: 32; color: row.low ? Theme.error : Theme.primary }
            }
        }
    }
}
