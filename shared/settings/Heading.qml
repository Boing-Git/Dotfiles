import QtQuick
import QtQuick.Layouts

// A group's name above its rows (title small, primary), after its symbol if it has one: 24 px under what's before it
// and 8 over its first row, with the column's own 2
Item {
    property alias text: name.text
    property string icon: ""
    Layout.fillWidth: true
    Layout.leftMargin: 16
    Layout.topMargin: 22
    Layout.bottomMargin: 6
    implicitHeight: 20
    implicitWidth: name.x + name.implicitWidth
    SymbolIcon { visible: parent.icon !== ""; anchors.verticalCenter: parent.verticalCenter; text: parent.icon; size: 20; filled: true; color: Colors.primary }
    Txt { id: name; x: parent.icon !== "" ? 28 : 0; width: parent.width - x; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; color: Colors.primary }
}
