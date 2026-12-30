import QtQuick

// M3E's navigation rail, to the token. Expanded (a wide window): 56 px items inset 12 px, the
// picked one in a full-round secondary-container indicator, icon 24 then the label (label
// large) 12 px after it, groups under their section headers (title small). Collapsed (a narrow
// window, or the menu button): 96 px wide, 80 px items, the icon in a 56 × 32 indicator and the
// label (label medium) under it. Picked: on-secondary-container; the rest on-surface-variant.
//   model: [{ header: "Shells" }, { id, label, icon, short }, ...]   (short: the collapsed label)
// With a searchHint it carries a search under the menu button (NixOS Manager's search of the
// whole app): M3's search bar when expanded (56 px, full round; 256 px here, under the bar's
// 360 px minimum, to fit the rail), and when collapsed a 56 px rounded square (the FAB shape, 16 px corners)
// in the same surface container high, where the FAB of an M3E rail would sit.
Item {
    id: rail
    property var model: []
    property string current: ""
    property bool expanded: true
    property string searchHint: ""
    property alias searchText: find.text
    function focusSearch() { if (expanded) find.focusInput(); else searchClicked() }
    signal picked(string id)
    onPicked: Sounds.play("tap")
    signal menuClicked()
    signal searched(string text)
    signal searchAccepted()             // Enter in the search
    signal searchClicked()

    implicitWidth: expanded ? 280 : 96
    // only the menu button animates it: the width the window opens at is taken as it is (sliding
    // from wide to narrow as the app opened pushed every page sideways)
    property bool moved: false
    Behavior on implicitWidth { enabled: rail.moved; NumberAnimation { duration: Look.defaultSpatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.defaultSpatial.bezier } }
    clip: true

    // the menu button: open or close the labels
    IconButton {
        id: menu
        x: rail.expanded ? 16 : (96 - width) / 2
        y: 20
        icon: rail.expanded ? "menu_open" : "menu"
        tip: rail.expanded ? "Narrow the menu" : "Widen the menu"
        onClicked: { rail.moved = true; rail.menuClicked() }
    }

    SearchBar {
        id: find
        visible: rail.searchHint !== "" && rail.expanded
        x: 12
        y: menu.y + menu.height + 12
        width: rail.width - 24
        placeholder: rail.searchHint
        onTextChanged: rail.searched(text)
        onAccepted: rail.searchAccepted()
    }
    Rectangle {
        id: findDot
        visible: rail.searchHint !== "" && !rail.expanded
        x: (96 - width) / 2
        y: menu.y + menu.height + 12
        width: 56
        height: 56
        radius: 16    // M3's FAB: a rounded square
        color: Colors.surface_container_high
        activeFocusOnTab: visible
        Keys.onSpacePressed: rail.searchClicked()
        Keys.onReturnPressed: rail.searchClicked()
        Keys.onEnterPressed: rail.searchClicked()
        Accessible.role: Accessible.Button
        Accessible.name: rail.searchHint
        Accessible.onPressAction: rail.searchClicked()
        FocusRing { corner: findDot.radius }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Colors.on_surface
            opacity: dotHit.pressed ? Look.pressed : findDot.activeFocus ? Look.focus : dotHit.containsMouse ? Look.hover : 0
            Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
        }
        SymbolIcon { anchors.centerIn: parent; text: "search"; size: 24; color: Colors.on_surface }
        MouseArea { id: dotHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rail.searchClicked() }
    }

    Flickable {
        id: places
        anchors.top: rail.searchHint === "" ? menu.bottom : rail.expanded ? find.bottom : findDot.bottom
        anchors.topMargin: rail.searchHint === "" ? 8 : 12
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        contentHeight: col.implicitHeight + 16
        // a small window: the last one in sight fades out, so it reads as a list that goes on
        Rectangle {
            parent: places
            z: 1
            anchors.bottom: parent.bottom
            width: parent.width
            height: 56
            opacity: Math.min(1, Math.max(0, places.contentHeight - places.height - places.contentY) / 40)
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha(Colors.surface, 0) }
                GradientStop { position: 1; color: Colors.surface }
            }
        }
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        Column {
            id: col
            width: parent.width
            spacing: rail.expanded ? 0 : 4
            Repeater {
                model: rail.model
                Item {
                    id: item
                    required property var modelData
                    readonly property bool header: !!modelData.header
                    readonly property bool on: !header && rail.current === modelData.id
                    // the picked one stays in sight, however it was picked
                    onOnChanged: if (on) { Qt.callLater(show); glyph.pop() }
                    function show() { places.contentY = Math.max(Math.min(places.contentY, y), y + height - places.height) }
                    activeFocusOnTab: !header
                    Keys.onReturnPressed: rail.picked(modelData.id)
                    Keys.onEnterPressed: rail.picked(modelData.id)
                    Keys.onSpacePressed: rail.picked(modelData.id)
                    Accessible.role: header ? Accessible.StaticText : Accessible.PageTab
                    Accessible.name: header ? modelData.header : modelData.label
                    Accessible.selected: on
                    Accessible.onPressAction: if (!header) rail.picked(modelData.id)
                    width: col.width
                    height: header ? (rail.expanded ? 48 : 12) : rail.expanded ? 56 : 56 + 4 + 16
                    // a section header: words when expanded, a hairline when not
                    Txt {
                        visible: item.header && rail.expanded
                        x: 28
                        anchors.verticalCenter: parent.verticalCenter
                        role: "titleSmall"
                        text: item.header ? item.modelData.header : ""
                        color: Colors.on_surface_variant
                    }
                    Rectangle {
                        visible: item.header && !rail.expanded
                        width: 40
                        height: 1
                        anchors.centerIn: parent
                        color: Colors.outline_variant
                    }

                    // the indicator: the whole row (expanded) or 56 × 32 round the icon
                    Rectangle {
                        id: pill
                        visible: !item.header
                        x: rail.expanded ? 12 : (parent.width - width) / 2
                        y: rail.expanded ? 0 : 0
                        width: rail.expanded ? parent.width - 24 : 56
                        height: rail.expanded ? 56 : 32
                        radius: height / 2
                        color: item.on ? Colors.secondary_container : "transparent"
                        Behavior on color { ColorAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: item.on ? Colors.on_secondary_container : Colors.on_surface
                            opacity: hit.pressed ? Look.pressed : item.activeFocus ? Look.focus : hit.containsMouse ? Look.hover : 0
                            Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
                        }
                        FocusRing { corner: pill.radius; shown: item.activeFocus }
                    }
                    SymbolIcon {
                        id: glyph
                        visible: !item.header
                        x: rail.expanded ? 12 + 16 : (parent.width - width) / 2
                        y: rail.expanded ? (56 - height) / 2 : (32 - height) / 2
                        text: item.header ? "" : item.modelData.icon
                        size: 24
                        filled: item.on
                        color: item.on ? Colors.on_secondary_container : Colors.on_surface_variant
                    }
                    Txt {
                        visible: !item.header
                        x: rail.expanded ? 12 + 16 + 24 + 12 : (parent.width - 80) / 2
                        y: rail.expanded ? (56 - height) / 2 : 32 + 4
                        width: rail.expanded ? parent.width - (12 + 16 + 24 + 12) - 24 - 12 : 80
                        horizontalAlignment: rail.expanded ? Text.AlignLeft : Text.AlignHCenter
                        elide: Text.ElideRight
                        role: rail.expanded ? "labelLarge" : "labelMedium"
                        emphasized: item.on && !rail.expanded
                        text: item.header ? "" : rail.expanded ? item.modelData.label : item.modelData.short || item.modelData.label
                        color: item.on ? (rail.expanded ? Colors.on_secondary_container : Colors.secondary) : Colors.on_surface_variant
                    }
                    MouseArea {
                        id: hit
                        enabled: !item.header
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: rail.picked(item.modelData.id)
                    }
                }
            }
        }
    }
}
