import QtQuick
import QtQuick.Layouts

// A group's name above its rows (title small, primary): 24 px under what's before it and 8 over
// its first row, with the column's own 2
Txt {
    Layout.fillWidth: true
    Layout.leftMargin: 16
    Layout.topMargin: 22
    Layout.bottomMargin: 6
    role: "titleSmall"
    color: Colors.primary
}
