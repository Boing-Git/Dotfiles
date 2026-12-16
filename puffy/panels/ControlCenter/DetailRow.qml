import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../.."
import "../../core/primitives" as Primitives

// A detail page's row (DetailPage.qml): its symbol in a circle that squares off and fills with
// primary while it's the one in use, a name, a status line, and room at the end for its own
// buttons (forget, a lock…).
Primitives.GroupedListItem {
    id: row
    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property bool subtitleError: false
    default property alias trailing: tail.data

    Layout.fillWidth: true
    Layout.preferredHeight: 64


    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 12

        Rectangle {
            Layout.preferredWidth: 40
            Layout.preferredHeight: 40
            radius: row.selected ? 12 : 20
            antialiasing: true
            color: row.selected ? Theme.primary : Vars.tColor(Theme.surface_container_highest, Vars.componentOpacity)
            Behavior on radius { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
            Behavior on color { ColorAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
            SymbolIcon {
                anchors.centerIn: parent
                text: row.icon
                size: 22
                filled: row.selected
                color: row.selected ? Theme.on_primary : Theme.on_surface_variant
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            QsText {
                Layout.fillWidth: true
                text: row.title
                elide: Text.ElideRight
                font.family: Vars.fontFamily
                font.pixelSize: 14
                setWeight: Font.Bold
                color: Theme.on_surface
            }
            QsText {
                Layout.fillWidth: true
                visible: text !== ""
                text: row.subtitle
                elide: Text.ElideRight
                font.family: Vars.fontFamily
                font.pixelSize: 12
                color: row.subtitleError ? Theme.error : Theme.on_surface_variant
            }
        }
        Row {
            id: tail
            Layout.alignment: Qt.AlignVCenter
            spacing: 4
        }
    }
}
