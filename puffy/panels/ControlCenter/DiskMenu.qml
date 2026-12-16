import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../.."
import "../../core/primitives" as Primitives

// Per-mount disk usage, opened from the "disk" tile in ModuleGrid (DetailPage.qml's frame): each
// drive's place, what's free, and how full it is.
DetailPage {
    id: diskMenu
    title: "Storage"
    subtitle: rows.length ? rows.length + (rows.length === 1 ? " drive" : " drives") : ""
    emptyText: rows.length === 0 ? "No mounted drives found" : ""

    // Supplied by ControlCenter.qml from ModuleGrid's diskRows, so there is a single Process
    // polling df rather than one per view.
    property var rows: []

    Repeater {
        model: diskMenu.rows
        delegate: Primitives.GroupedListItem {
            id: diskRow
            required property var modelData
            required property int index
            Layout.fillWidth: true
            Layout.preferredHeight: 68
            isFirst: index === 0
            isLast: index === diskMenu.rows.length - 1
            // primary while there's room, secondary once it's filling, tertiary near full
            readonly property color fillColor: modelData.percent >= 90 ? Theme.tertiary : (modelData.percent >= 75 ? Theme.secondary : Theme.primary)
            onClicked: Qt.openUrlExternally("file://" + modelData.target)

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                anchors.topMargin: 12
                anchors.bottomMargin: 14
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    QsText {
                        Layout.fillWidth: true
                        text: diskRow.modelData.target
                        font.family: Vars.fontFamily
                        font.pixelSize: 14
                        setWeight: Font.Bold
                        color: Theme.on_surface
                        elide: Text.ElideMiddle
                    }
                    QsText {
                        text: (diskRow.modelData.avail / 1073741824).toFixed(0) + " GB free   ·   " + Math.round(diskRow.modelData.percent) + "%"
                        font.family: Vars.fontFamily
                        font.pixelSize: 12
                        color: Theme.on_surface_variant
                    }
                }
                // how full, as the OSDs' slim bar (one level look across Puffy)
                Primitives.SlimBar {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 8
                    value: diskRow.modelData.percent / 100
                    fill: diskRow.fillColor
                    Behavior on value { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                }
            }
        }
    }
}
