import QtQuick
import QtQuick.Layouts

// Feature cards in a grid: three across, two on a narrow page
GridLayout {
    id: grid
    property var features: []
    property bool showShells: false
    Layout.fillWidth: true
    Layout.topMargin: 8
    columns: width > 720 ? 3 : 2
    columnSpacing: 12
    rowSpacing: 12
    Repeater { model: grid.features; FeatureCard { showShells: grid.showShells } }
    // a short last row keeps its columns' width
    Repeater {
        model: (grid.columns - grid.features.length % grid.columns) % grid.columns
        Item { Layout.fillWidth: true; Layout.preferredWidth: 1 }
    }
}
