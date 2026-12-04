import QtQuick
import QtQuick.Layouts

// A page of the app the way SettingsList lays one out: a column at most 880 px wide, centred,
// scrolling, with an optional note on top. Its children go into the column (ListRow, Heading, …).
Item {
    id: page
    property string note: ""
    default property alias content: col.data
    // SettingsList's choice menu: menu.open(item, options, labels, current, pick)
    readonly property alias menu: choices

    Flickable {
        id: scroll
        anchors.fill: parent
        contentHeight: col.implicitHeight + 24
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        ColumnLayout {
            id: col
            width: Math.min(scroll.width, 880)
            x: (scroll.width - width) / 2
            spacing: 0
            Txt {
                visible: page.note !== ""
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.bottomMargin: 8
                role: "bodyMedium"
                wrapMode: Text.Wrap
                text: page.note
                color: Colors.on_surface_variant
            }
        }
    }
    ChoiceMenu { id: choices; anchors.fill: parent; z: 10 }
}
