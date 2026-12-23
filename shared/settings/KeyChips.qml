import QtQuick

// A shortcut's keys, a chip each: Shortcuts' rows and Guide's. `live`: on a picked row, while
// its keys are being recorded.
Row {
    id: chips
    property var keys: []
    property bool live: false
    spacing: 6
    Repeater {
        model: chips.keys
        Rectangle {
            required property string modelData
            height: 28
            width: Math.max(28, key.implicitWidth + 16)
            radius: Look.cornerSmall
            color: chips.live ? Colors.surface : Colors.surface_container_high
            border.width: 1
            border.color: Colors.outline_variant
            Txt { id: key; anchors.centerIn: parent; role: "labelLarge"; text: parent.modelData; color: Colors.on_surface }
        }
    }
}
