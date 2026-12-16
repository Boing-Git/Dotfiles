import QtQuick
import QtQuick.Layouts
import "../../theme"

// The header of every page that opens from a control-centre tile (the Wi-Fi, Bluetooth, Display
// and Storage pages, the wallpapers, the shortcuts): back (or close, when it wasn't opened from
// the control centre), the title, a line saying what's going on, a loading indicator while
// busy, the page's on / off, and room after them for the page's own controls (a search field
// fills it with `wideTrailing`). The page puts it by the pill's edge.
RowLayout {
    id: header
    property string title: ""
    property string subtitle: ""
    property string backIcon: "arrow_back"
    property bool busy: false
    property bool hasToggle: false
    property bool toggleOn: false
    property bool wideTrailing: false
    default property alias trailing: tail.data
    signal back()
    signal toggled()

    Layout.fillWidth: true
    spacing: Vars.spacingMedium

    IconButton {
        icon: header.backIcon
        onClicked: header.back()
    }
    ColumnLayout {
        Layout.fillWidth: !header.wideTrailing
        spacing: 0
        QsText {
            text: header.title
            font.family: Vars.fontFamily
            font.pixelSize: 22
            setWeight: Font.Bold
            color: Theme.on_surface
        }
        QsText {
            visible: text !== ""
            Layout.fillWidth: true
            Layout.maximumWidth: header.wideTrailing ? 220 : -1
            text: header.subtitle
            elide: Text.ElideRight
            font.family: Vars.fontFamily
            font.pixelSize: 12
            color: Theme.on_surface_variant
        }
    }
    LoadingIndicator {
        Layout.preferredWidth: 32
        Layout.preferredHeight: 32
        visible: header.busy
        running: header.busy && header.visible
    }
    RowLayout {
        id: tail
        Layout.fillWidth: header.wideTrailing
        spacing: Vars.spacingSmall
    }
    ToggleSwitch {
        visible: header.hasToggle
        checked: header.toggleOn
        onToggled: header.toggled()
    }
}
