import QtQuick

// M3's switch, with its symbol in the knob. The one it sits in takes the click.
Rectangle {
    id: knob
    property bool on: false
    property bool held: false
    width: 52; height: 32
    radius: 16
    color: on ? Colors.primary : Colors.surface_container_highest
    border.width: 2
    border.color: on ? Colors.primary : Colors.outline
    Behavior on color { ColorAnimation { duration: Ease.fade } }
    Behavior on border.color { ColorAnimation { duration: Ease.fade } }
    Rectangle {
        width: 24; height: 24
        radius: 12
        x: knob.on ? 24 : 4
        anchors.verticalCenter: parent.verticalCenter
        scale: knob.held ? 1.18 : 1
        color: knob.on ? Colors.on_primary : Colors.outline
        Behavior on x { Move { ease: Ease.control } }
        Behavior on scale { Move { ease: Ease.control } }
        Behavior on color { ColorAnimation { duration: Ease.fade } }
        SymbolIcon { anchors.centerIn: parent; size: 16; weight: 600; text: knob.on ? "check" : "close"; color: knob.on ? Colors.primary : Colors.surface_container_highest }
    }
}
