import QtQuick

// How the bar works, the first few times it opens: a symbol and a word for each key.
Row {
    id: hints
    spacing: 6
    Repeater {
        model: [["keyboard", "Type to find"], ["swap_vert", "Up, down or scroll"], ["keyboard_tab", "Next kind"], ["keyboard_return", "Use it"]]
        Rectangle {
            required property var modelData
            width: line.implicitWidth + 26
            height: 36
            radius: 18
            color: Colors.surface_container_high
            Row {
                id: line
                anchors.centerIn: parent
                spacing: 7
                SymbolIcon { anchors.verticalCenter: parent.verticalCenter; text: modelData[0]; size: 18; weight: 600; color: Colors.primary }
                SmoothText { anchors.verticalCenter: parent.verticalCenter; text: modelData[1]; font.pixelSize: 13; font.weight: 700; color: Colors.on_surface }
            }
        }
    }
}
