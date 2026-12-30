import QtQuick
import QtQuick.Layouts

// A page of the app the way SettingsList lays one out: a column at most 880 px wide, centred,
// scrolling, with an optional note on top. Its children go into the column (ListRow, Heading, …);
// `header` items (tabs, a search bar) stay put above it, M3's pinned bar: a hairline under them
// once something has scrolled underneath.
Item {
    id: page
    property string note: ""
    default property alias content: col.data
    property alias header: top.data
    // SettingsList's choice menu: menu.open(item, options, labels, current, pick)
    readonly property alias menu: choices
    // the bottom is near (a screen or so away): an endless list loads its next page (Discover)
    signal nearEnd()
    function toTop() { scroll.contentY = 0 }

    ColumnLayout {
        id: top
        width: Math.min(page.width, 880)
        x: (page.width - width) / 2
        spacing: 0
    }
    Rectangle {
        visible: top.implicitHeight > 0 && scroll.contentY > 0
        y: top.implicitHeight
        z: 1
        width: page.width
        height: 1
        color: Colors.outline_variant
    }

    Flickable {
        id: scroll
        anchors.fill: parent
        anchors.topMargin: top.implicitHeight
        contentHeight: col.implicitHeight + 24
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        onContentYChanged: if (contentHeight - contentY - height < 900) page.nearEnd()
        onContentHeightChanged: if (contentHeight - contentY - height < 900) page.nearEnd()
        ColumnLayout {
            id: col
            width: Math.min(scroll.width, 880)
            x: (scroll.width - width) / 2
            spacing: 2          // between a segmented list's rows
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
    // (the keyboard's focus is kept in sight by the window: keynav.js follow)
    ChoiceMenu { id: choices; anchors.fill: parent; z: 10 }
}
