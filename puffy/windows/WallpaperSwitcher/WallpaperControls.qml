import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import "../.."
import "../../theme"
import "../../core/primitives" as Primitives
import QtCore

ColumnLayout {
    id: controlsRoot
    spacing: Vars.spacingMedium
    Layout.fillWidth: true

    property var rootRef: null
    property var settingsRef: null
    property var loadWallpapersProcRef: null
    property var gridViewRef: null
    property var autocompleteProcRef: null
    property var autocompleteModelRef: null
    property alias filterText: bar.text
    // Exposed so a hide-on-scroll container can keep this bar on screen while it's actually
    // being typed in, instead of yanking it away out from under an in-progress keystroke.
    readonly property bool hasFocus: bar.isActiveFocus

    function focusSearch() { Qt.callLater(() => { bar.forceActiveFocus(); }); }
    function clearSearch() { bar.text = ""; }

    // the shared M3E search bar (Primitives.SearchBar); Down and Enter hand the keys to the
    // grid, Escape clears the search and then closes
    Primitives.SearchBar {
        id: bar
        Layout.fillWidth: true
        keepFocus: true
        showIcon: true
        placeholderText: "Search wallpapers..."
        onDownPressed: if (gridViewRef) gridViewRef.forceActiveFocus()
        onReturnPressed: if (gridViewRef) gridViewRef.forceActiveFocus()
        onEscapePressed: if (text !== "") text = ""; else rootRef.expanded = false
    }
}
